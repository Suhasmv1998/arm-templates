# Azure Bicep learning projects

These three labs progress from deploying individual Azure resources to connecting a network and running an event-driven .NET application. Each lab uses its own resource group and can be run independently.

| Lab | What you build | Deployment entry point |
|---|---|---|
| [01 - Storage and diagnostics](./01-storage/) | Private blob storage, Key Vault and diagnostic logs in Log Analytics | [main.bicep](./01-storage/main.bicep) |
| [02 - Networking](./02-networking/) | Web and application subnets, network security groups (NSGs) and route tables | Five templates, starting with [01-vnet](./02-networking/01-vnet/main.bicep) |
| [03 - Serverless file processing](./03-serverless/) | Two Azure Functions that transform uploaded text using a setting from Key Vault | [Infrastructure](./03-serverless/main.bicep), [function code](./03-serverless/function-code/), then [Event Grid](./03-serverless/modules/event-grid-subscription.bicep) |

## Before you start

Use PowerShell 7 on Windows with the [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) and [Bicep CLI](https://learn.microsoft.com/azure/azure-resource-manager/bicep/install). Lab 03 also needs the [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0). The ZIP deployment below does not require Azure Functions Core Tools.

**Run the commands from `bicep-learning`, the folder containing this README.** Keep the same PowerShell session throughout a lab so the variables remain available. From the repository root:

```powershell
Set-Location .\bicep-learning
az login
az account list --output table
az account set --subscription "<subscription-id-or-name>"
az account show --output table
az bicep version
```

The examples use `centralindia`. The templates default to the resource group's location. For Lab 03, choose a region that supports Azure Functions Flex Consumption and the .NET 10 isolated runtime.

You need permission to create the resources. Lab 03 also creates role assignments, which **Contributor alone cannot do**. Use an identity with the appropriate permissions, for example Contributor plus Role Based Access Control Administrator at the lab resource group scope. Data access to blobs and secrets is separate from permission to deploy resources.

These are learning environments, not production configurations. Review the [cleanup instructions](#clean-up) before deploying.

## 01 - Storage and diagnostics

[01-storage/main.bicep](./01-storage/main.bicep) creates:

- A `StorageV2` account with `Standard_LRS`, HTTPS only, minimum TLS 1.2 and public blob access disabled. The `mycontainer` container is private.
- A Standard Key Vault with soft delete and Azure RBAC enabled. **This template does not assign any roles.**
- A `PerGB2018` Log Analytics workspace with 30-day retention.
- Two diagnostic settings using the `Dedicated` destination for resource-specific tables:

| Diagnostic setting | Scope | Enabled categories | Log Analytics table |
|---|---|---|---|
| `blob-to-log-analytics` | Blob service | `StorageRead`, `StorageWrite`, `StorageDelete` | `StorageBlobLogs` |
| `keyvault-to-log-analytics` | Key Vault | `AuditEvent` | `AZKVAuditLogs` |

### Deploy and validate

```powershell
$rg = "bicep-lab-01-rg"
$template = ".\01-storage\main.bicep"
az group create --name $rg --location centralindia
az deployment group what-if --resource-group $rg --template-file $template
az deployment group create --resource-group $rg --name project-01-storage `
    --template-file $template --query properties.outputs --output json
```

The outputs are `accountName` and `blobEndpoint`. The default storage account name is derived from the resource group ID. To override it, pass `--parameters storageAccountName=<globally-unique-name>` to both deployment commands.

In the portal, check the container and both diagnostic settings. With appropriate data-plane access, perform a blob operation and a Key Vault operation. After ingestion, run these queries separately in the workspace's **Logs** pane:

```kusto
StorageBlobLogs
| top 20 by TimeGenerated desc
| project TimeGenerated, OperationName, StatusCode
```

```kusto
AZKVAuditLogs
| top 20 by TimeGenerated desc
| project TimeGenerated, OperationName, ResultType
```

Tables may not appear until the first records arrive. If a table stays empty, check the diagnostic setting's scope, enabled categories and destination workspace.

## 02 - Networking

There is **no single networking deployment template**. Each stage has its own `main.bicep`. Run the stages in order in the same resource group.

| Stage | What changes |
|---|---|
| [01-vnet](./02-networking/01-vnet/main.bicep) | Creates `vnet-bicep-lab-02` (`10.20.0.0/16`) and two subnets. |
| [02-nsg](./02-networking/02-nsg/main.bicep) | Creates `web-nsg` and `app-nsg` with inbound security rules. |
| [03-nsg-association](./02-networking/03-nsg-association/main.bicep) | References the existing VNet and NSGs and attaches each NSG to its subnet. |
| [04-route-tables](./02-networking/04-route-tables/main.bicep) | Creates `web-rt` and `app-rt`, each with a `block-database-subnet` route. |
| [05-route-table-association](./02-networking/05-route-table-association/main.bicep) | Attaches the route tables and explicitly preserves the NSG associations. |

### Final topology

| Subnet | Prefix | NSG | Route table |
|---|---|---|---|
| `web-subnet` | `10.20.1.0/24` | `web-nsg` | `web-rt` |
| `app-subnet` | `10.20.2.0/24` | `app-nsg` | `app-rt` |

Both route tables discard traffic to `10.20.3.0/24` using next hop `None`. This is the default `databaseSubnetPrefix` **route destination**, not a third deployed subnet. The lab does not create VMs or a database.

| NSG | Priority | Inbound rule | Source | Protocol / destination port | Action |
|---|---:|---|---|---|---|
| `web-nsg` | 100 | `AllowHTTP` | `Internet` | TCP / 80 | Allow |
| `web-nsg` | 200 | `AllowHTTPS` | `Internet` | TCP / 443 | Allow |
| `app-nsg` | 100 | `AllowWebSubnetToApp` | `10.20.1.0/24` | TCP / 8080 | Allow |
| `app-nsg` | 200 | `DenyOtherVnetInbound` | `VirtualNetwork` | Any / any | Deny |

Lower priorities run first. On `app-nsg`, the specific web-to-app allowance takes precedence over the broader deny. `VirtualNetwork` is a service tag and can cover more than the local VNet address space.

### Deploy and validate

Use the default VNet name throughout: stage 05 references it by name. If you repeat stage 01 or 03, reapply stage 05 because earlier subnet definitions omit later associations.

```powershell
$rg = "bicep-lab-02-rg"
az group create --name $rg --location centralindia

$stages = @(
    "01-vnet"
    "02-nsg"
    "03-nsg-association"
    "04-route-tables"
    "05-route-table-association"
)
foreach ($stage in $stages) {
    $template = ".\02-networking\$stage\main.bicep"
    az deployment group create --resource-group $rg --name "network-$stage" `
        --template-file $template --confirm-with-what-if --output none
    if ($LASTEXITCODE -ne 0) { throw "Deployment stopped at $stage" }
}
```

Review each preview before confirming. Check the final subnet associations, rule priorities and route destinations:

```powershell
az network vnet subnet list --resource-group $rg --vnet-name vnet-bicep-lab-02 `
    --query "[].{Subnet:name,Prefix:addressPrefix,NSG:networkSecurityGroup.id,RouteTable:routeTable.id}" --output json
foreach ($tier in "web", "app") {
    az network nsg rule list --resource-group $rg --nsg-name "$tier-nsg" --output table
    az network route-table route list --resource-group $rg --route-table-name "$tier-rt" --output table
}
```

## 03 - Serverless file processing

Upload a text file to `uploads`. The app uses Event Grid and a queue to separate notification from processing. The output has the same blob name as the input.

```text
uploads/{name}  ->  Event Grid: Microsoft.Storage.BlobCreated
                              |
                    BlobToQueueFunction
                              |
                    processing-events queue
                              |
                    QueueProcessorFunction  ->  Key Vault: ProcessingMode
                              |             ->  Read uploads/{name}
                              v
                    processed/{name}
```

- [BlobToQueueFunction.cs](./03-serverless/function-code/BlobToQueueFunction.cs) uses `BlobTriggerSource.EventGrid` and a queue output binding. The JSON message contains `BlobName` and `UploadedAtUtc`, not the file contents.
- [QueueProcessorFunction.cs](./03-serverless/function-code/QueueProcessorFunction.cs) reads `ProcessingMode` from Key Vault for each message, downloads the original blob and writes the result with overwrite enabled. `uppercase` and `lowercase` transform the text; other values leave it unchanged. A missing secret is an error.

### Infrastructure and permissions

[03-serverless/main.bicep](./03-serverless/main.bicep) deploys five modules. The C# package, `ProcessingMode` secret and Event Grid subscription are **separate steps**.

| Module | Resources and configuration |
|---|---|
| [storage.bicep](./03-serverless/modules/storage.bicep) | Storage account with Shared Key access disabled, private `uploads`, `processed` and `deployments` containers, and the `processing-events` queue. |
| [key-vault.bicep](./03-serverless/modules/key-vault.bicep) | RBAC-enabled Key Vault with seven-day soft-delete retention. |
| [observability.bicep](./03-serverless/modules/observability.bicep) | Workspace-based Application Insights and a Log Analytics workspace with 30-day retention. |
| [function-app.bicep](./03-serverless/modules/function-app.bicep) | Linux Flex Consumption (`FC1`), .NET 10 isolated worker, system-assigned managed identity and deployment storage in `deployments`. |
| [role-assignments.bicep](./03-serverless/modules/role-assignments.bicep) | Grants the app identity Storage Blob Data Owner, Storage Queue Data Contributor and Storage Account Contributor on storage, plus Key Vault Secrets User on the vault. |

The app's roles do not grant your signed-in user access. For the examples below, the operator needs **Key Vault Secrets Officer** on the vault and **Storage Blob Data Contributor** on storage, or equivalent permissions. Allow time for grants to propagate. The lab's Storage Account Contributor role includes management permissions; review its scope before reusing this design.

### 1. Deploy infrastructure and capture the generated names

```powershell
$rg = "bicep-lab-03-rg"
$deployment = "project-03-serverless"
$template = ".\03-serverless\main.bicep"
az group create --name $rg --location centralindia
az deployment group what-if --resource-group $rg --template-file $template
az deployment group create --resource-group $rg --name $deployment `
    --template-file $template --output none
if ($LASTEXITCODE -ne 0) { throw "Infrastructure deployment failed" }

$outputs = az deployment group show --resource-group $rg --name $deployment `
    --query properties.outputs --output json | ConvertFrom-Json
$functionAppName = $outputs.functionAppName.value
$storageAccountName = $outputs.storageAccountName.value
$keyVaultName = $outputs.keyVaultName.value
$applicationInsightsName = $outputs.applicationInsightsName.value
```

The suffix is derived from the subscription and resource group IDs. For an existing deployment, set `$deployment` to its actual name and run the output lookup instead of redeploying.

### 2. Set the processing mode

```powershell
az keyvault secret set --vault-name $keyVaultName --name ProcessingMode `
    --value uppercase --output none
```

This creates a new secret version if one already exists. To try the other transformation, set the value to `lowercase` and upload a new file.

### 3. Publish the .NET worker and verify both triggers

An infrastructure deployment creates the Function App, not the functions. Publish the [worker project](./03-serverless/function-code/function-code.csproj) and package the **contents** of the publish directory so `host.json` and `functions.metadata` are at the ZIP root. Include the `.azurefunctions` directory with its binding extensions.

```powershell
$buildDir = Join-Path $env:TEMP ("functions-" + [guid]::NewGuid().ToString("N"))
$publishDir = Join-Path $buildDir "publish"
$zip = Join-Path $buildDir "worker.zip"
dotnet publish .\03-serverless\function-code\function-code.csproj -c Release -o $publishDir
if ($LASTEXITCODE -ne 0) { throw "Worker publish failed" }
[System.IO.Compression.ZipFile]::CreateFromDirectory($publishDir, $zip)

az functionapp deployment source config-zip --resource-group $rg --name $functionAppName `
    --src $zip --build-remote false --timeout 240
if ($LASTEXITCODE -ne 0) { throw "ZIP deployment failed" }

az functionapp function list --resource-group $rg --name $functionAppName `
    --query "[].{Function:name,Disabled:isDisabled}" --output table
```

Expect `BlobToQueueFunction` and `QueueProcessorFunction`, both with `Disabled` set to `False`. If either is missing, check [monitoring and troubleshooting](#monitoring-and-troubleshooting) before continuing. A successful package upload alone does not prove the worker started.

### 4. Connect Event Grid

Deploy [event-grid-subscription.bicep](./03-serverless/modules/event-grid-subscription.bicep) only **after** the blob trigger is registered. It looks up the blob extension system key and uses it to configure the webhook. Do not print or commit the full webhook URL.

```powershell
az deployment group create --resource-group $rg --name project-03-eventgrid `
    --template-file .\03-serverless\modules\event-grid-subscription.bicep `
    --parameters storageAccountName=$storageAccountName functionAppName=$functionAppName `
    --query properties.outputs --output json
```

The `uploads-blob-created` subscription selects `Microsoft.Storage.BlobCreated` events under `/blobServices/default/containers/uploads/blobs/`. Writes to `processed` do not trigger the workflow. Upload a **new** blob after subscription creation; earlier uploads are not replayed.

### 5. Test the complete workflow

With `ProcessingMode` set to `uppercase`, use the included [sample.txt](./03-serverless/function-code/sample.txt). A unique name prevents an older result from being mistaken for a successful run.

```powershell
$sample = ".\03-serverless\function-code\sample.txt"
$blob = "sample-$([guid]::NewGuid().ToString('N')).txt"
$result = Join-Path $env:TEMP $blob
az storage blob upload --account-name $storageAccountName --auth-mode login `
    --container-name uploads --name $blob --file $sample --output none
if ($LASTEXITCODE -ne 0) { throw "Upload failed" }

$deadline = (Get-Date).AddMinutes(2)
do {
    Start-Sleep -Seconds 5
    $exists = az storage blob exists --account-name $storageAccountName --auth-mode login `
        --container-name processed --name $blob --query exists --output tsv
    if ($LASTEXITCODE -ne 0) { throw "Could not check the processed container" }
} until ($exists -eq "true" -or (Get-Date) -ge $deadline)
if ($exists -ne "true") { throw "No result yet for $blob. Check Application Insights." }

az storage blob download --account-name $storageAccountName --auth-mode login `
    --container-name processed --name $blob --file $result --output none
if ($LASTEXITCODE -ne 0) { throw "Download failed" }
$actual = Get-Content -Raw $result
if ($actual -cne (Get-Content -Raw $sample).ToUpperInvariant()) { throw "Unexpected output for $blob" }
$actual
```

Expected output:

```text
HELLO FROM AZURE BICEP
THIS IS MY THIRD PROJECT
TESTING MANAGED IDENTITY
```

### Monitoring and troubleshooting

[host.json](./03-serverless/function-code/host.json) selects OpenTelemetry. [Program.cs](./03-serverless/function-code/Program.cs) configures Functions worker telemetry and enables the Azure Monitor exporter when `APPLICATIONINSIGHTS_CONNECTION_STRING` is set.

In **Application Insights > Logs**, check both function executions:

```kusto
requests
| where timestamp > ago(30m)
| where name has_any ("BlobToQueueFunction", "QueueProcessorFunction")
| project timestamp, name, success, duration, operation_Id
| order by timestamp desc
```

In the **Log Analytics workspace > Logs**, use the workspace table names to inspect startup, processing and errors:

```kusto
union (AppTraces | project TimeGenerated, AppRoleInstance, Message),
      (AppExceptions | project TimeGenerated, AppRoleInstance, Message = coalesce(InnermostMessage, OuterMessage))
| where TimeGenerated > ago(30m)
| where Message contains "functions loaded" or Message contains "Worker process"
    or Message contains "Exception" or Message contains "Processing file"
    or Message contains "Successfully processed" or Message contains "New blob uploaded"
| order by TimeGenerated desc
```

Check the deployment log and setting **names** without printing connection strings:

```powershell
az functionapp log deployment show --resource-group $rg --name $functionAppName `
    --query "[].{Time:log_time,Message:message}" --output table
az functionapp config appsettings list --resource-group $rg --name $functionAppName `
    --query "[].name" --output tsv
```

| Symptom | What to check |
|---|---|
| ZIP deployed but zero functions listed, or trigger sync returns 502 | Look for `0 functions loaded`, worker restarts and the first startup exception. In this lab, mixing the classic Functions Application Insights integration with Application Insights 3.x caused an `ITelemetryInitializer` type-load failure. Use the OpenTelemetry setup in the project and republish. |
| No new telemetry | Verify `APPLICATIONINSIGHTS_CONNECTION_STRING` points to the deployed Application Insights resource. Allow for ingestion delay and compare `AppRoleInstance` during rollouts. |
| Host or binding storage errors | Check `AzureWebJobsStorage__accountName`, `BlobStorageConnection__blobServiceUri`, `BlobStorageConnection__queueServiceUri` and `QueueStorageConnection__queueServiceUri`. Each connection prefix also has a `__credential` setting of `managedidentity` in Azure. Verify the app identity's storage roles. |
| Blob trigger never runs | Check that the Event Grid subscription succeeded, the blob trigger uses the Event Grid source and the new file is in `uploads`. If webhook validation failed, verify both functions are registered before repeating step 4. |
| Queue trigger runs but no output appears | Verify `KEY_VAULT_URI`, `STORAGE_ACCOUNT_NAME`, the `ProcessingMode` secret and the app identity's Key Vault and blob data permissions. |

### Local development

For local hosting, install [Azure Functions Core Tools v4](https://learn.microsoft.com/azure/azure-functions/functions-run-local). Create your own `03-serverless/function-code/local.settings.json`; it is not tracked. Configure `FUNCTIONS_WORKER_RUNTIME` as `dotnet-isolated`, host storage and both binding connections. Start [Azurite](https://learn.microsoft.com/azure/storage/common/storage-use-azurite) if using `UseDevelopmentStorage=true`.

```powershell
Push-Location .\03-serverless\function-code
try { func start } finally { Pop-Location }
```

Azurite alone does not reproduce Event Grid delivery. The queue processor also uses `DefaultAzureCredential`, `KEY_VAULT_URI` and `STORAGE_ACCOUNT_NAME` to access Key Vault and the Azure Blob endpoint directly. Use the deployed smoke test above to verify the full workflow.

## Source control

The repository ignores `*.json` by default. The [function project's ignore rules](./03-serverless/function-code/.gitignore) explicitly include `host.json` and exclude `local.settings.json`, `bin/` and `obj/`. Keep generated ARM JSON, deployment ZIPs, credentials, webhook keys and local settings out of source control.

## Clean up

Azure resources can incur charges. **Deleting a resource group removes everything in it.** Select only the lab you intend to remove, inspect its contents and confirm deletion when prompted:

```powershell
$rg = "bicep-lab-03-rg"  # Or bicep-lab-01-rg / bicep-lab-02-rg
az resource list --resource-group $rg --output table
az group delete --name $rg
```

Soft-deleted Key Vault names may remain unavailable when you recreate a lab with the same resource group name.