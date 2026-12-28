# Sales Order App

An SAP CAP (Node.js) backend with three SAP Fiori elements apps.

## Start

```sh
npm install
npx cds deploy     # first time, and after every change in db/
npm run dev        # cds watch
```

Open <http://localhost:4004/launchpad.html> and sign in:

| User | Password | Role | Can do |
|---|---|---|---|
| alice | alice | SalesManager | Everything, including approve |
| bob | bob | SalesRep | Only bob's own orders, cannot approve |
| carol | carol | Auditor | Read only, plus analytics |

These users exist only in development.

## What is where

| Path | Content |
|---|---|
| `db/schema.cds` | Data model |
| `db/data-privacy.cds`, `db/change-tracking.cds` | Audit log and change history |
| `srv/sales-service.*` | Orders: draft, status flow, validation, roles, business rules |
| `srv/catalog-service.*` | Products, category tree, reviews |
| `srv/analytics-service.cds` | Revenue facts for charts |
| `srv/invoice-service.*` | Internal service, called through the event queue |
| `srv/shop-service.*` | Public REST API |
| `srv/external/` | Credit check of another system, mocked locally |
| `app/sskcapproj1`, `app/products`, `app/analytics` | The three Fiori apps |
| `_i18n/` | Texts in English and German |

## Checks

```sh
npm run lint
npm test
npm run build:ui
```

## Good to know

- `cds deploy` keeps your data (`schema_evolution: auto`), but resets rows that come from `db/data/*.csv`.
  Do not add `--to sqlite`: that ignores the setting and rebuilds all tables.
- All users, customers, prices and exchange rates are sample data.
