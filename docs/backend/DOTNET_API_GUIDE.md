# .NET 8 Core Web API - Azure Cost Dashboard Backend

## Quick Start

```bash
dotnet new webapi -n AzureCostDashboard.Api
cd AzureCostDashboard.Api
dotnet add package Microsoft.EntityFrameworkCore.SqlServer
dotnet add package Microsoft.EntityFrameworkCore.Design
dotnet add package Microsoft.AspNetCore.Authentication.JwtBearer
dotnet add package AutoMapper.Extensions.Microsoft.DependencyInjection
dotnet add package Swashbuckle.AspNetCore
```

## Project Structure

```
AzureCostDashboard.Api/
├── Controllers/
│   ├── CostRecordsController.cs
│   ├── BudgetAlertsController.cs
│   ├── UsersController.cs
│   ├── DashboardController.cs
│   └── LookupsController.cs
├── Models/
│   ├── Entities/
│   │   ├── CostRecord.cs
│   │   ├── Subscription.cs
│   │   ├── ResourceGroup.cs
│   │   ├── Service.cs
│   │   ├── Location.cs
│   │   ├── BudgetAlert.cs
│   │   ├── User.cs
│   │   ├── Role.cs
│   │   ├── UserRole.cs
│   │   └── UserResourceGroupAccess.cs
│   └── DTOs/
│       ├── CostRecordDto.cs
│       ├── CostSummaryDto.cs
│       ├── DailyCostDto.cs
│       ├── BudgetAlertDto.cs
│       ├── UserDto.cs
│       └── FilterParams.cs
├── Data/
│   └── AppDbContext.cs
├── Services/
│   ├── ICostService.cs
│   ├── CostService.cs
│   ├── IBudgetService.cs
│   ├── BudgetService.cs
│   ├── IUserService.cs
│   └── UserService.cs
├── Middleware/
│   └── RbacMiddleware.cs
├── Program.cs
└── appsettings.json
```

---

## Key Files

### appsettings.json
```json
{
  "ConnectionStrings": {
    "DefaultConnection": "Server=localhost;Database=AzureCostDashboard;Trusted_Connection=True;TrustServerCertificate=True;"
  },
  "Jwt": {
    "Key": "your-secret-key-min-32-chars-long!!",
    "Issuer": "AzureCostDashboard",
    "Audience": "AzureCostDashboardClient"
  }
}
```

### Program.cs
```csharp
using Microsoft.EntityFrameworkCore;
using AzureCostDashboard.Api.Data;
using AzureCostDashboard.Api.Services;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddDbContext<AppDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("DefaultConnection")));

builder.Services.AddScoped<ICostService, CostService>();
builder.Services.AddScoped<IBudgetService, BudgetService>();
builder.Services.AddScoped<IUserService, UserService>();

builder.Services.AddControllers();
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

builder.Services.AddCors(options =>
    options.AddPolicy("AllowFrontend", p =>
        p.WithOrigins("http://localhost:5173").AllowAnyHeader().AllowAnyMethod()));

var app = builder.Build();

if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

app.UseCors("AllowFrontend");
app.UseAuthorization();
app.MapControllers();
app.Run();
```

### Data/AppDbContext.cs
```csharp
using Microsoft.EntityFrameworkCore;
using AzureCostDashboard.Api.Models.Entities;

namespace AzureCostDashboard.Api.Data;

public class AppDbContext : DbContext
{
    public AppDbContext(DbContextOptions<AppDbContext> options) : base(options) { }

    public DbSet<CostRecord> CostRecords => Set<CostRecord>();
    public DbSet<Subscription> Subscriptions => Set<Subscription>();
    public DbSet<ResourceGroup> ResourceGroups => Set<ResourceGroup>();
    public DbSet<Service> Services => Set<Service>();
    public DbSet<Location> Locations => Set<Location>();
    public DbSet<BudgetAlert> BudgetAlerts => Set<BudgetAlert>();
    public DbSet<BudgetNotification> BudgetNotifications => Set<BudgetNotification>();
    public DbSet<User> Users => Set<User>();
    public DbSet<Role> Roles => Set<Role>();
    public DbSet<UserRole> UserRoles => Set<UserRole>();
    public DbSet<UserResourceGroupAccess> UserResourceGroupAccess => Set<UserResourceGroupAccess>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<UserRole>()
            .HasIndex(ur => new { ur.UserId, ur.RoleId }).IsUnique();

        modelBuilder.Entity<UserResourceGroupAccess>()
            .HasIndex(a => new { a.UserId, a.ResourceGroupId }).IsUnique();

        modelBuilder.Entity<ResourceGroup>()
            .HasIndex(rg => new { rg.Name, rg.SubscriptionId }).IsUnique();

        modelBuilder.Entity<CostRecord>()
            .HasIndex(c => new { c.UsageDate, c.ResourceGroupId });

        // Seed roles
        modelBuilder.Entity<Role>().HasData(
            new Role { Id = 1, Name = "admin", Description = "Full access" },
            new Role { Id = 2, Name = "editor", Description = "Edit assigned RGs" },
            new Role { Id = 3, Name = "viewer", Description = "Read-only" }
        );
    }
}
```

### Models/Entities/CostRecord.cs
```csharp
namespace AzureCostDashboard.Api.Models.Entities;

public class CostRecord
{
    public long Id { get; set; }
    public DateOnly UsageDate { get; set; }
    public int SubscriptionId { get; set; }
    public int ResourceGroupId { get; set; }
    public string ResourceName { get; set; } = string.Empty;
    public string ResourceType { get; set; } = string.Empty;
    public int ServiceId { get; set; }
    public string? MeterCategory { get; set; }
    public int LocationId { get; set; }
    public decimal Cost { get; set; }
    public string Currency { get; set; } = "USD";

    // Navigation
    public Subscription Subscription { get; set; } = null!;
    public ResourceGroup ResourceGroup { get; set; } = null!;
    public Service Service { get; set; } = null!;
    public Location Location { get; set; } = null!;
}
```

### Controllers/DashboardController.cs
```csharp
using Microsoft.AspNetCore.Mvc;
using AzureCostDashboard.Api.Services;
using AzureCostDashboard.Api.Models.DTOs;

namespace AzureCostDashboard.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public class DashboardController : ControllerBase
{
    private readonly ICostService _costService;

    public DashboardController(ICostService costService)
    {
        _costService = costService;
    }

    [HttpGet("summary")]
    public async Task<ActionResult<CostSummaryDto>> GetSummary(
        [FromQuery] FilterParams filters)
    {
        var summary = await _costService.GetSummaryAsync(filters);
        return Ok(summary);
    }

    [HttpGet("daily-costs")]
    public async Task<ActionResult<List<DailyCostDto>>> GetDailyCosts(
        [FromQuery] FilterParams filters)
    {
        var data = await _costService.GetDailyCostsAsync(filters);
        return Ok(data);
    }

    [HttpGet("cost-by-resource-group")]
    public async Task<ActionResult> GetCostByResourceGroup(
        [FromQuery] FilterParams filters)
    {
        var data = await _costService.GetCostByResourceGroupAsync(filters);
        return Ok(data);
    }

    [HttpGet("cost-by-service")]
    public async Task<ActionResult> GetCostByService(
        [FromQuery] FilterParams filters)
    {
        var data = await _costService.GetCostByServiceAsync(filters);
        return Ok(data);
    }

    [HttpGet("top-resources")]
    public async Task<ActionResult> GetTopResources(
        [FromQuery] FilterParams filters, [FromQuery] int limit = 10)
    {
        var data = await _costService.GetTopResourcesAsync(filters, limit);
        return Ok(data);
    }

    [HttpGet("cost-by-subscription")]
    public async Task<ActionResult> GetCostBySubscription(
        [FromQuery] FilterParams filters)
    {
        var data = await _costService.GetCostBySubscriptionAsync(filters);
        return Ok(data);
    }
}
```

### Controllers/UsersController.cs
```csharp
using Microsoft.AspNetCore.Mvc;
using AzureCostDashboard.Api.Services;
using AzureCostDashboard.Api.Models.DTOs;

namespace AzureCostDashboard.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public class UsersController : ControllerBase
{
    private readonly IUserService _userService;

    public UsersController(IUserService userService)
    {
        _userService = userService;
    }

    [HttpGet]
    public async Task<ActionResult<List<UserDto>>> GetAll() =>
        Ok(await _userService.GetAllUsersAsync());

    [HttpGet("{id}")]
    public async Task<ActionResult<UserDto>> GetById(Guid id)
    {
        var user = await _userService.GetUserByIdAsync(id);
        return user is null ? NotFound() : Ok(user);
    }

    [HttpPost]
    public async Task<ActionResult<UserDto>> Create([FromBody] CreateUserDto dto)
    {
        var user = await _userService.CreateUserAsync(dto);
        return CreatedAtAction(nameof(GetById), new { id = user.Id }, user);
    }

    [HttpPut("{id}")]
    public async Task<ActionResult> Update(Guid id, [FromBody] UpdateUserDto dto)
    {
        await _userService.UpdateUserAsync(id, dto);
        return NoContent();
    }

    [HttpDelete("{id}")]
    public async Task<ActionResult> Delete(Guid id)
    {
        await _userService.DeleteUserAsync(id);
        return NoContent();
    }

    [HttpPut("{id}/role")]
    public async Task<ActionResult> UpdateRole(Guid id, [FromBody] UpdateRoleDto dto)
    {
        await _userService.UpdateUserRoleAsync(id, dto.Role);
        return NoContent();
    }

    [HttpPut("{id}/resource-groups")]
    public async Task<ActionResult> UpdateResourceGroups(
        Guid id, [FromBody] UpdateResourceGroupsDto dto)
    {
        await _userService.UpdateUserResourceGroupsAsync(id, dto.ResourceGroupIds);
        return NoContent();
    }
}
```

### Controllers/BudgetAlertsController.cs
```csharp
using Microsoft.AspNetCore.Mvc;
using AzureCostDashboard.Api.Services;
using AzureCostDashboard.Api.Models.DTOs;

namespace AzureCostDashboard.Api.Controllers;

[ApiController]
[Route("api/[controller]")]
public class BudgetAlertsController : ControllerBase
{
    private readonly IBudgetService _budgetService;

    public BudgetAlertsController(IBudgetService budgetService)
    {
        _budgetService = budgetService;
    }

    [HttpGet]
    public async Task<ActionResult<List<BudgetAlertDto>>> GetAll() =>
        Ok(await _budgetService.GetAllAsync());

    [HttpPost]
    public async Task<ActionResult<BudgetAlertDto>> Create([FromBody] CreateBudgetDto dto)
    {
        var budget = await _budgetService.CreateAsync(dto);
        return Created($"api/budgetalerts/{budget.Id}", budget);
    }

    [HttpDelete("{id}")]
    public async Task<ActionResult> Delete(Guid id)
    {
        await _budgetService.DeleteAsync(id);
        return NoContent();
    }

    [HttpGet("{id}/status")]
    public async Task<ActionResult> GetStatus(Guid id) =>
        Ok(await _budgetService.GetBudgetStatusAsync(id));
}
```

### Models/DTOs/FilterParams.cs
```csharp
namespace AzureCostDashboard.Api.Models.DTOs;

public class FilterParams
{
    public string? Subscription { get; set; }
    public string? ResourceGroup { get; set; }
    public string? Service { get; set; }
    public DateOnly? StartDate { get; set; }
    public DateOnly? EndDate { get; set; }
}

public class CostSummaryDto
{
    public decimal TotalCost { get; set; }
    public decimal MtdCost { get; set; }
    public decimal PreviousMonthCost { get; set; }
    public decimal DailyAverage { get; set; }
    public decimal ChangePercent { get; set; }
    public int ResourceCount { get; set; }
}

public class DailyCostDto
{
    public string Date { get; set; } = string.Empty;
    public decimal Cost { get; set; }
}

public class UserDto
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string Role { get; set; } = string.Empty;
    public string? Department { get; set; }
    public List<string> AssignedResourceGroups { get; set; } = new();
    public DateTime? LastActiveAt { get; set; }
}

public class CreateUserDto
{
    public string Name { get; set; } = string.Empty;
    public string Email { get; set; } = string.Empty;
    public string Role { get; set; } = "viewer";
    public string? Department { get; set; }
    public List<int> ResourceGroupIds { get; set; } = new();
}

public class UpdateUserDto
{
    public string? Name { get; set; }
    public string? Email { get; set; }
    public string? Department { get; set; }
}

public class UpdateRoleDto { public string Role { get; set; } = string.Empty; }
public class UpdateResourceGroupsDto { public List<int> ResourceGroupIds { get; set; } = new(); }

public class BudgetAlertDto
{
    public Guid Id { get; set; }
    public string Name { get; set; } = string.Empty;
    public string Scope { get; set; } = string.Empty;
    public string ScopeValue { get; set; } = string.Empty;
    public decimal BudgetAmount { get; set; }
    public int AlertAtPercent { get; set; }
    public decimal CurrentSpend { get; set; }
    public decimal PercentUsed { get; set; }
}

public class CreateBudgetDto
{
    public string Name { get; set; } = string.Empty;
    public string Scope { get; set; } = string.Empty;
    public string ScopeValue { get; set; } = string.Empty;
    public decimal BudgetAmount { get; set; }
    public int AlertAtPercent { get; set; } = 80;
}
```

## API Endpoints Summary

| Method | Endpoint | Description |
|--------|----------|-------------|
| GET | `/api/dashboard/summary` | Cost summary with filters |
| GET | `/api/dashboard/daily-costs` | Daily cost breakdown |
| GET | `/api/dashboard/cost-by-resource-group` | Grouped by RG |
| GET | `/api/dashboard/cost-by-service` | Grouped by service |
| GET | `/api/dashboard/top-resources` | Top N costly resources |
| GET | `/api/dashboard/cost-by-subscription` | Grouped by subscription |
| GET | `/api/users` | List all users |
| POST | `/api/users` | Create user |
| PUT | `/api/users/{id}` | Update user |
| DELETE | `/api/users/{id}` | Delete user |
| PUT | `/api/users/{id}/role` | Change role |
| PUT | `/api/users/{id}/resource-groups` | Assign RG access |
| GET | `/api/budgetalerts` | List budgets |
| POST | `/api/budgetalerts` | Create budget |
| DELETE | `/api/budgetalerts/{id}` | Delete budget |
| GET | `/api/budgetalerts/{id}/status` | Budget spend status |

## EF Core Migration Commands

```bash
dotnet ef migrations add InitialCreate
dotnet ef database update
```

## Connect React Frontend

Update your React app to call these endpoints instead of using mock data. Create an API service layer:

```typescript
// src/services/api.ts
const API_BASE = import.meta.env.VITE_API_URL || 'https://localhost:5001/api';

export const api = {
  dashboard: {
    summary: (filters) => fetch(`${API_BASE}/dashboard/summary?${new URLSearchParams(filters)}`).then(r => r.json()),
    dailyCosts: (filters) => fetch(`${API_BASE}/dashboard/daily-costs?${new URLSearchParams(filters)}`).then(r => r.json()),
    costByResourceGroup: (filters) => fetch(`${API_BASE}/dashboard/cost-by-resource-group?${new URLSearchParams(filters)}`).then(r => r.json()),
  },
  users: {
    getAll: () => fetch(`${API_BASE}/users`).then(r => r.json()),
    create: (data) => fetch(`${API_BASE}/users`, { method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify(data) }).then(r => r.json()),
    delete: (id) => fetch(`${API_BASE}/users/${id}`, { method: 'DELETE' }),
  },
  budgets: {
    getAll: () => fetch(`${API_BASE}/budgetalerts`).then(r => r.json()),
    create: (data) => fetch(`${API_BASE}/budgetalerts`, { method: 'POST', headers: {'Content-Type':'application/json'}, body: JSON.stringify(data) }).then(r => r.json()),
  }
};
```
