using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Azure.Storage.Blobs;
using CsvHelper;
using System.Globalization;
using CsvHelper.Configuration;
using System.Collections.Generic;

class Program
{
    static async Task Main(string[] args)
    {
        string connStr = "DefaultEndpointsProtocol=https;AccountName=cloudgeneebucket;AccountKey=<ACCOUNT_KEY>;EndpointSuffix=core.windows.net";
        
        try
        {
            var blobServiceClient = new BlobServiceClient(connStr);
            Console.WriteLine("Listing all containers:");
            await foreach (var container in blobServiceClient.GetBlobContainersAsync())
            {
                Console.WriteLine("- " + container.Name);
            }
        }
        catch (Exception ex) { Console.WriteLine("Exception: " + ex.Message); }
    }
}
