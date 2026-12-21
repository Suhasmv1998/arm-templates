using System.Text.Json;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Extensions.Logging;

public class BlobToQueueFunction
{
    [Function(nameof(BlobToQueueFunction))]
    [QueueOutput("processing-events", Connection = "QueueStorageConnection")]
    public string Run(
        [BlobTrigger(
            "uploads/{name}",
            Connection = "BlobStorageConnection",
            Source = BlobTriggerSource.EventGrid)]
        Stream blob,

        string name,
        FunctionContext context)
    {
        var logger = context.GetLogger(nameof(BlobToQueueFunction));

        logger.LogInformation(
            "New blob uploaded: {BlobName}", name);

        var message = new BlobUploadedMessage(
            name,
            DateTimeOffset.UtcNow);

        return JsonSerializer.Serialize(message);
    }
}

public sealed record BlobUploadedMessage(
    string BlobName,
    DateTimeOffset UploadedAtUtc);