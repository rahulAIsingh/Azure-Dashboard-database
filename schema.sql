-- ============================================================
-- Azure Cost Dashboard - SQL Server Database Schema
-- Target: Microsoft SQL Server 2019+
-- ============================================================

CREATE DATABASE AzureCostDashboard;
GO
USE AzureCostDashboard;
GO

-- ============================================================
-- 1. LOOKUP / REFERENCE TABLES
-- ============================================================

CREATE TABLE Subscriptions (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(200) NOT NULL UNIQUE,
    SubscriptionId NVARCHAR(100) NULL, -- Azure subscription GUID
    IsActive BIT NOT NULL DEFAULT 1,
    CreatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE()
);

CREATE TABLE ResourceGroups (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(200) NOT NULL,
    SubscriptionId INT NOT NULL REFERENCES Subscriptions(Id),
    Location NVARCHAR(100) NULL,
    IsActive BIT NOT NULL DEFAULT 1,
    CreatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    UNIQUE (Name, SubscriptionId)
);

CREATE TABLE Services (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(200) NOT NULL UNIQUE -- e.g. Compute, Storage, Database
);

CREATE TABLE Locations (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(200) NOT NULL UNIQUE -- e.g. East US, West Europe
);

-- ============================================================
-- 2. CORE COST DATA
-- ============================================================

CREATE TABLE CostRecords (
    Id BIGINT IDENTITY(1,1) PRIMARY KEY,
    UsageDate DATE NOT NULL,
    SubscriptionId INT NOT NULL REFERENCES Subscriptions(Id),
    ResourceGroupId INT NOT NULL REFERENCES ResourceGroups(Id),
    ResourceName NVARCHAR(300) NOT NULL,
    ResourceType NVARCHAR(300) NOT NULL, -- e.g. Microsoft.Compute/virtualMachines
    ServiceId INT NOT NULL REFERENCES Services(Id),
    MeterCategory NVARCHAR(200) NULL,
    LocationId INT NOT NULL REFERENCES Locations(Id),
    Cost DECIMAL(18,4) NOT NULL,
    Currency NVARCHAR(10) NOT NULL DEFAULT 'USD',
    CreatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE()
);

-- Performance indexes
CREATE NONCLUSTERED INDEX IX_CostRecords_UsageDate ON CostRecords(UsageDate) INCLUDE (Cost);
CREATE NONCLUSTERED INDEX IX_CostRecords_ResourceGroup ON CostRecords(ResourceGroupId, UsageDate) INCLUDE (Cost);
CREATE NONCLUSTERED INDEX IX_CostRecords_Service ON CostRecords(ServiceId, UsageDate) INCLUDE (Cost);
CREATE NONCLUSTERED INDEX IX_CostRecords_Subscription ON CostRecords(SubscriptionId, UsageDate) INCLUDE (Cost);

-- ============================================================
-- 3. BUDGET ALERTS
-- ============================================================

CREATE TABLE BudgetAlerts (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    Name NVARCHAR(200) NOT NULL,
    Scope NVARCHAR(50) NOT NULL, -- 'resourceGroup', 'subscription', 'service'
    ScopeValue NVARCHAR(200) NOT NULL,
    BudgetAmount DECIMAL(18,2) NOT NULL,
    AlertAtPercent INT NOT NULL DEFAULT 80, -- trigger at this % of budget
    IsActive BIT NOT NULL DEFAULT 1,
    CreatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    UpdatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE()
);

CREATE TABLE BudgetNotifications (
    Id BIGINT IDENTITY(1,1) PRIMARY KEY,
    BudgetAlertId UNIQUEIDENTIFIER NOT NULL REFERENCES BudgetAlerts(Id) ON DELETE CASCADE,
    NotificationType NVARCHAR(50) NOT NULL, -- 'email', 'webhook'
    SentAt DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    CurrentSpend DECIMAL(18,2) NOT NULL,
    BudgetAmount DECIMAL(18,2) NOT NULL,
    PercentUsed DECIMAL(5,2) NOT NULL
);

-- ============================================================
-- 4. USER MANAGEMENT & RBAC
-- ============================================================

CREATE TABLE Users (
    Id UNIQUEIDENTIFIER PRIMARY KEY DEFAULT NEWID(),
    Name NVARCHAR(200) NOT NULL,
    Email NVARCHAR(300) NOT NULL UNIQUE,
    Department NVARCHAR(200) NULL,
    IsActive BIT NOT NULL DEFAULT 1,
    LastActiveAt DATETIME2 NULL,
    CreatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE(),
    UpdatedAt DATETIME2 NOT NULL DEFAULT GETUTCDATE()
);

CREATE TABLE Roles (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    Name NVARCHAR(50) NOT NULL UNIQUE, -- 'admin', 'editor', 'viewer'
    Description NVARCHAR(500) NULL
);

CREATE TABLE UserRoles (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    UserId UNIQUEIDENTIFIER NOT NULL REFERENCES Users(Id) ON DELETE CASCADE,
    RoleId INT NOT NULL REFERENCES Roles(Id),
    UNIQUE (UserId, RoleId)
);

CREATE TABLE UserResourceGroupAccess (
    Id INT IDENTITY(1,1) PRIMARY KEY,
    UserId UNIQUEIDENTIFIER NOT NULL REFERENCES Users(Id) ON DELETE CASCADE,
    ResourceGroupId INT NOT NULL REFERENCES ResourceGroups(Id),
    UNIQUE (UserId, ResourceGroupId)
);

-- ============================================================
-- 5. SEED DATA
-- ============================================================

INSERT INTO Roles (Name, Description) VALUES
('admin', 'Full access to all resource groups and settings'),
('editor', 'Can view and modify assigned resource groups'),
('viewer', 'Read-only access to assigned resource groups');

INSERT INTO Subscriptions (Name) VALUES
('Production-Sub'), ('Development-Sub'), ('Staging-Sub');

INSERT INTO Services (Name) VALUES
('Compute'), ('Storage'), ('Database'), ('Networking'), ('AI + Machine Learning'), ('Analytics');

INSERT INTO Locations (Name) VALUES
('East US'), ('West Europe'), ('Southeast Asia'), ('Central US');

INSERT INTO ResourceGroups (Name, SubscriptionId) VALUES
('Prod-RG', 1), ('Dev-RG', 2), ('Staging-RG', 3),
('Data-RG', 1), ('ML-RG', 1), ('Network-RG', 1);
GO
