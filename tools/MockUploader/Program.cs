using System;
using System.IO;
using System.Text;
using System.Threading.Tasks;
using Azure.Storage.Blobs;

class Program
{
    static async Task Main(string[] args)
    {
        string connectionString = "DefaultEndpointsProtocol=https;AccountName=cloudgeneebucket;AccountKey=<ACCOUNT_KEY>;EndpointSuffix=core.windows.net";
        string containerName = "cgbilling";
        
        var blobServiceClient = new BlobServiceClient(connectionString);
        var containerClient = blobServiceClient.GetBlobContainerClient(containerName);
        
        await containerClient.CreateIfNotExistsAsync();

        string csvContent = "date,subscriptionName,resourceGroupName,resourceName,meterName,productName,meterSubCategory,serviceFamily,meterCategory,consumedService,location,costInUsd,billingCurrency\n" +
                            $"{DateTime.UtcNow.ToString("MM/dd/yyyy", System.Globalization.CultureInfo.InvariantCulture)},Dev-Environment-Sub,rg-dev-backend,vm-dev-worker,B4ms,Virtual Machines,Premium SSD Managed Disks,Compute,Virtual Machines,Virtual Machines,West US,45.20,USD\n" +
                            $"{DateTime.UtcNow.AddDays(-1).ToString("MM/dd/yyyy", System.Globalization.CultureInfo.InvariantCulture)},Dev-Environment-Sub,rg-dev-backend,storage-dev-logs,Standard,Storage Accounts,Storage Accounts,Storage,Storage,Storage,West US,12.30,USD\n" + 
                            $"{DateTime.UtcNow.ToString("MM/dd/yyyy", System.Globalization.CultureInfo.InvariantCulture)},Production Data,rg-prod-core,vm-prod-web,Standard,Virtual Machines,Premium SSD Managed Disks,Compute,Virtual Machines,Virtual Machines,East US,150.25,USD\n" +
                            $"{DateTime.UtcNow.AddDays(-1).ToString("MM/dd/yyyy", System.Globalization.CultureInfo.InvariantCulture)},Production Data,rg-prod-core,db-prod-sql,Standard,SQL Databases,SQL Databases,Data,Data,SQL Database,East US,85.50,USD\n";

        string fileName = $"mock_mock_data_{DateTime.UtcNow.Ticks}.csv";
        var blobClient = containerClient.GetBlobClient(fileName);

        using (var stream = new MemoryStream(Encoding.UTF8.GetBytes(csvContent)))
        {
            await blobClient.UploadAsync(stream, overwrite: true);
        }

        Console.WriteLine($"Uploaded {fileName} to blob storage successfully.");
    }
}
