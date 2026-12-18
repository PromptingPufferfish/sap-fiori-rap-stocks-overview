# Stocks Overview

Stocks Overview is a managed ABAP RAP list report for tracking securities
by ISIN and displaying their latest available prices in EUR.

## Run locally

Open the repository root in VS Code with Open RAP Runtime installed
(tested with 0.8.3). Run `rapt check .` and then
`rapt launchpad dev launchpad.json` in the integrated terminal.
Open http://localhost:8090/ for the app and service metadata tiles
or http://localhost:8080/ui/index.html for the app directly.

Run only one development session per checkout. The launchpad starts
the app itself. Running a separate `rapt dev .` at the same time can
interrupt rebuilds because both use the same build folder and database.
Stop the current session before switching modes.

The shared project starts empty. Choose **Create** and enter an ISIN
such as `DE0007164600` (SAP). Choose **Refresh prices** to update all
saved rows. On save, the app checks the format
and checksum locally, then retrieves the stock name and price. New or
changed ISINs require a named listing from Yahoo Finance. A price can
be unavailable even when the name is confirmed. Refresh preserves the
previous name if the lookup fails. Reloading the page reads the last
saved results. Local PGlite data lives in .rapt/dev/data.

## Price limits

On the object page, enter either or both EUR limits with up to four
decimal places. Leave a limit empty or enter zero to disable it. Negative
limits and a lower limit above the upper limit cannot be saved.

| Price status | Meaning |
| --- | --- |
| Red | Below the lower limit or above the upper limit |
| Yellow | Inside the limits and at most 5% from either limit, including equality |
| Green | Outside both warning bands and within all enabled limits, or no limits set |
| Neutral | No usable quote or an invalid draft range |

For a lower limit of EUR 100 and an upper limit of EUR 200, the yellow
bands are EUR 100 through 105 and EUR 190 through 200. Status uses the
displayed EUR price. Changing limits recalculates it locally. Choose
**Refresh prices** to update stored quotes and initialize older entries.

## SAP BTP ABAP Environment

The repository targets ABAP for Cloud Development. The SAP application
consists of the ABAP classes, CDS views and annotations, managed draft
behavior, active and draft tables, service definition and OData V4 UI
binding in `src/`. All business logic runs in ABAP. Open RAP Runtime,
Node.js, `launchpad.json`, `rapt/` and the companion `.astabl` file
are only used for local development. SAP uses the serialized table XML.

1. In ADT, link the Git repository via the abapGit Repositories view to
   an empty customer package in a development software component. Use
   English and a transport request appropriate for that package. The ZIP
   can also be used with an abapGit client supporting offline import.
2. Check for name conflicts, pull and activate all objects together.
   Verify that both `ZST_STOCK` and `ZST_D_STOCK` are active. Run the
   tenant's ABAP Cloud checks. No table contents are included.
3. Review access controls and outbound connectivity below. In ADT open
   `ZST_UI_STOCK_O4`, publish the local endpoint if necessary and preview
   `Stock` in SAP Fiori elements. The preview uses SAP's standard UI.
   Deployment of a standalone launchpad app, business catalogs and
   user role assignments is separate from previewing this service.
4. Create a draft with `DE0007164601` and verify that saving fails.
   Correct the ISIN to `DE0007164600`, save and check for SAP SE and
   a EUR quote. Edit it to `US5949181045`, save and check Microsoft
   and USD conversion. Refresh prices and delete the test entry.

SAP documentation covers [abapGit import](https://help.sap.com/docs/sap-btp-abap-environment/abap-environment/import-content-from-abapgit-repository-into-abap-environment)
and [service publication and preview](https://help.sap.com/docs/ABAP_PLATFORM_NEW/fc4c71aa50014fd1b43721701471913d/b58a3c27df4e406f9335d4b346f6be04-197.html).

## Privacy and access

This demo permits all CRUD operations and price refreshes. It has no
per-user data isolation. Use an isolated development environment and
implement authorization checks before granting access to other users.
When a draft ISIN changes, even before activation, or on refresh,
the app sends each valid ISIN to
`query2.finance.yahoo.com` and requests ticker and currency quotes from
`query1.finance.yahoo.com` over HTTPS. Refresh processes all saved rows.
Use only identifiers you are permitted to share with this provider.
No API key is bundled. Keep local data and credentials outside the
tracked files. Review staged changes before sharing.

## Quote behavior

The managed RAP behavior in src/zbp_st_r_stock.clas.locals_imp.abap calls
src/zcl_stock_quote.clas.abap. The class checks the ISIN checksum, sends
the code to Yahoo Finance search and uses the first Yahoo Finance listing.
Check the returned ticker. The chart API provides the regular market
price and UTC quote time. Foreign prices use the latest available FX
rate into EUR, which may have a different timestamp. Prices are stored as
text with four decimal places, so price sorting is lexical.

Quotes can be delayed or from the previous trading session. The unofficial
endpoints can change, rate-limit requests or lack coverage. Refresh runs
sequentially and replaces failed quotes with an empty price and a status.
This local development project uses standard mode. SAP system activation
and outbound connectivity have not been tested.
