using System.Text.Json;

using Azure.Identity;
using Azure.Security.KeyVault.Secrets;
using Azure.Storage.Blobs;

using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;

public class QueueProcessorFunction
{
    // Reuse credentials and SDK clients across function invocations.
    private static readonly DefaultAzureCredential Credential = new();

    private static string GetRequiredSetting(string name)
    {
        return Environment.GetEnvironmentVariable(name)
            ?? throw new InvalidOperationException(
                $"Missing application setting: {name}");
    }

    private static readonly Lazy<SecretClient> KeyVaultClient = new(
        () => new SecretClient(
            new Uri(GetRequiredSetting("KEY_VAULT_URI")),
            Credential));

    private static readonly Lazy<BlobServiceClient> StorageClient = new(
        () => new BlobServiceClient(
            new Uri(
                $"https://{GetRequiredSetting("STORAGE_ACCOUNT_NAME")}.blob.core.windows.net"),
            Credential));

    [Function(nameof(QueueProcessorFunction))]
    public async Task Run(
        [QueueTrigger(
            "processing-events",
            Connection = "QueueStorageConnection")]
        string message,

        FunctionContext context)
    {
        var logger = context.GetLogger(nameof(QueueProcessorFunction));

        // 1. Deserialize queue message
        var uploadEvent =
            JsonSerializer.Deserialize<BlobUploadedMessage>(
                message,
                new JsonSerializerOptions
                {
                    PropertyNameCaseInsensitive = true
                })
            ?? throw new InvalidOperationException(
                "Invalid blob upload message.");

        logger.LogInformation(
            "Processing file: {BlobName}",
            uploadEvent.BlobName);

        // 2. Read ProcessingMode from Key Vault
        var secretResponse =
            await KeyVaultClient.Value.GetSecretAsync("ProcessingMode");

        string mode = secretResponse.Value.Value
            .Trim()
            .ToLowerInvariant();

        // 3. Read original blob
        var storage = StorageClient.Value;

        var uploadsContainer =
            storage.GetBlobContainerClient("uploads");

        var sourceBlob =
            uploadsContainer.GetBlobClient(uploadEvent.BlobName);

        var download = await sourceBlob.DownloadContentAsync();

        string content = download.Value.Content.ToString();

        // 4. Process according to Key Vault configuration
        string processedContent = mode switch
        {
            "uppercase" => content.ToUpperInvariant(),
            "lowercase" => content.ToLowerInvariant(),
            _ => content
        };

        // 5. Upload processed file
        var processedContainer =
            storage.GetBlobContainerClient("processed");

        var outputBlob =
            processedContainer.GetBlobClient(uploadEvent.BlobName);

        await outputBlob.UploadAsync(
            BinaryData.FromString(processedContent),
            overwrite: true);

        logger.LogInformation(
            "Successfully processed {BlobName} using {Mode}",
            uploadEvent.BlobName,
            mode);
    }
}