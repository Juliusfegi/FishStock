# FishStock Inventory and Replenishment System

A role-based web inventory application for fishing supply stores. SWI-Prolog classifies stock, recommends reorder quantities, authenticates accounts, enforces roles, and persists inventory, suppliers, stock movements, replenishment approvals, and managed staff accounts.

## Project structure

```text
backend/
  data.pl        Product facts and inventory persistence
  rules.pl       Stock classification, recommendations, and product rules
  workflow.pl    Suppliers, stock movements, and replenishment approvals
  accounts.pl    Managed staff accounts and password hashes
  main.pl        Loads and re-exports the FishStock Prolog modules
  server.pl      HTTP API and static frontend handlers
  inventory.json Inventory data (created on first launch)
  workflow.json  Supplier, stock history, and order data (created on first launch)
  staff_users.json Managed staff data (created on first launch)
frontend/
  index.html    Application UI
  style.css     Application styles
  app.js        Browser behavior and API requests
tests/
  inventory_tests.pl
```

## Roles

- **Admin:** manage products, suppliers, and staff accounts; record stock movements; approve replenishment; and export inventory/history reports.
- **Staff:** view inventory and recommendations, record stock in/out, and review or export stock movement history.

The initial administrator and staff login are configured through environment variables when starting the server. Administrators can create additional managed staff accounts in the application. Managed passwords are stored as hashes in `backend/staff_users.json`; environment-configured accounts cannot be removed in the application. Do not commit credentials or generated account data.

## Requirements

- SWI-Prolog 8.4 or newer
- A modern web browser

## Run

1. Install SWI-Prolog from [swi-prolog.org](https://www.swi-prolog.org/Download.html).
2. Open PowerShell in this project folder.
3. Configure the admin and user credentials for this PowerShell window:

   ```text
   $env:FISHSTOCK_ADMIN_USERNAME = Read-Host "Admin username"
   $adminPassword = Read-Host "Admin password" -AsSecureString
   $env:FISHSTOCK_ADMIN_PASSWORD = (New-Object System.Net.NetworkCredential("", $adminPassword)).Password
   $env:FISHSTOCK_USER_USERNAME = Read-Host "User username"
   $userPassword = Read-Host "User password" -AsSecureString
   $env:FISHSTOCK_USER_PASSWORD = (New-Object System.Net.NetworkCredential("", $userPassword)).Password
   ```

4. Start the server:

   ```text
   swipl -q -s backend/server.pl
   ```

   If `swipl` is not recognized, use:

   ```text
   & "C:\Program Files\swipl\bin\swipl.exe" -q -s backend/server.pl
   ```

5. Open [http://localhost:8000](http://localhost:8000) and sign in with either account. Keep the PowerShell window and server running while using the web app; closing the server makes its API unavailable.
6. To stop the server, press `Ctrl+C`. Environment credentials are only set for that PowerShell window.

The first launch creates `backend/inventory.json` with sample products. Supplier directory changes, stock movement history, and replenishment approvals persist in `backend/workflow.json`; managed staff accounts persist in `backend/staff_users.json`. These files are created beside the Prolog modules and should be backed up with the application data. Inventory changes persist across restarts.

Admins can add products only with a supplier in the directory. Staff can record deliveries and stock released from the store; stock cannot be reduced below zero. Admins can additionally adjust counts directly, and those adjustments appear in stock history. Replenishment approvals use the current recommendation and prevent duplicate approvals while an order remains approved. A stock receipt above the reorder point marks the corresponding approved order received.

## Prolog logic and sample queries

Start the SWI-Prolog REPL from the project folder:

```text
swipl
?- [backend/main].
?- product_status(0, 10, Status).
Status = out_of_stock.
?- replenishment_recommendation(sinker_2oz, Name, _, 0, 10, 30, Unit, _, Status, Quantity).
Name = 'Lead Sinker 2 oz',
Unit = piece,
Status = out_of_stock,
Quantity = 30.
?- product_status(11, 10, Status).
Status = in_stock.
```

`product_status/3` uses ordered rules and a cut to classify inventory. `replenishment_recommendation/10` joins inventory facts with that classification and computes the number of units needed to reach target stock. `set_product_stock/2`, `add_product/8`, `update_product/8`, and `delete_product/1` validate and persist admin changes. The HTTP session role and active account are checked by SWI-Prolog before every protected operation.

## Tests

Run the automated Prolog tests from the project folder:

```text
swipl -q -s tests/inventory_tests.pl
```

Automated Prolog test results:

| Test | Result |
|---|---|
| Zero stock is classified as out of stock | Passed |
| Stock at reorder point is classified as low | Passed |
| Stock above reorder point is healthy | Passed |
| Out-of-stock recommendation reaches target (30 pieces) | Passed |
| Healthy item produces no reorder recommendation | Passed |
| Negative stock update is rejected | Passed |
| New product with negative stock is rejected | Passed |
| Target below reorder point is rejected | Passed |
| Duplicate product ID is rejected | Passed |
| Stock-out cannot exceed available stock | Passed |
| Stock movement requires a positive quantity | Passed |
| A supplier linked to a product cannot be deleted | Passed |
| Approval quantity must match the current recommendation | Passed |
| Managed staff password is verified against its hash | Passed |

Frontend JavaScript syntax and all referenced HTML element IDs were also checked. Restart the server after changing the Prolog backend so it loads the new routes and workflows.

## Team and references

- Group members and individual responsibilities: **add your names and tasks here**.
- Project repository URL: **add your GitHub repository URL here**.
- Libraries: SWI-Prolog HTTP and JSON libraries (included with SWI-Prolog).
- Original project implementation; disclose any reused code or AI assistance according to your course requirements.
