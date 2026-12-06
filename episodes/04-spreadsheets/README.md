# Episode 4: CoCo in Excel and Google Sheets

Finance and an APAC store manager open the same spreadsheet and ask Snowflake the same question in plain English, through **Snowflake CoCo for Excel / Google Sheets** (preview). Each gets a different, correct answer, because the rules live in Snowflake:
- a **row access policy** limits the APAC manager to APAC stores;
- a **masking policy** hides unit costs (and so margins) from everyone but Finance;
- one **semantic view** (`SNOWBREW_FINANCE`) defines revenue and margin for everyone.

**Standalone:** you don't need Episodes 1–3. Run on top of them, it creates its own `SHEETS` schema and leaves the rest alone.

## Files

| File | Run where | What it does |
|---|---|---|
| [`setup.sql`](setup.sql) | Snowsight worksheet → **Run All** (~45 s) | Two business roles, the data, both policies, the semantic view and one OAuth client for both add-ins. The last result is the `OAUTH_CLIENT_ID` and `ACCOUNT_IDENTIFIER` you paste into the add-in. |
| [`cleanup.sql`](cleanup.sql) | Snowsight worksheet → **Run All** (~20 s) | Drops the `SHEETS` schema, the OAuth client and the two roles. Keeps `SNOWBREW_LAB`, `MCP_LAB_ROLE` and the warehouse. |

## Quick start

1. Run `setup.sql`. Copy the two values from the last result.
2. Install CoCo:
   - **Google Sheets:** Extensions → Add-ons → Get add-ons → *Snowflake CoCo for Google Sheets* → Install → Extensions → Snowflake CoCo → Open Coco.
   - **Excel (Microsoft 365, Windows desktop):** sideload the manifest; the PowerShell block is in the article.
3. Sign in with Role `SNOWBREW_FINANCE_ROLE`, ask *"Show revenue by store for Jun–Sep 2026 from the SNOWBREW_FINANCE semantic view"*: 8 stores.
4. Sign out, sign in with Role `SNOWBREW_APAC_MANAGER_ROLE`, ask again: 6 stores, empty margins.

## Gotchas

- **`ACCOUNTADMIN`, `SECURITYADMIN` and `ORGADMIN` can't sign in** to the add-ins (blocked for OAuth). Use the lab's roles.
- **Snowflake governs the query, not the spreadsheet.** Data loaded under one role stays in the sheet after you switch roles, and CoCo will read it. `/refresh` re-runs a table as the current role (it refreshes the table on the active sheet; in Manual mode, click Accept).
- **Excel `=CORTEX.*` cell functions returned `#NAME?`** on my machine although Excel registered them and the add-in connected all 7. Reported to Snowflake.
- **CoCo's numbers were always right; its descriptions weren't** ("chart moved", "column now shows margin %"). Check the cells.
- **The Sheets Marketplace add-in ran an older script build** (`4b72ee0`) and asked me to paste `Code.gs` by hand for pivots. Everything else worked without it.

**Tested:** 13 Nov and 4–6 Dec 2026 · AWS ap-northeast-1 · Enterprise · Excel desktop (Windows 11, Current Channel), add-in 1.0.2.0/1.0.2.1 · Google Sheets add-in from the Marketplace · every value checked against SQL as each role · setup 42–46 s, cleanup 21 s (then setup again on top, clean) · CoCo usage ~1.1–1.2 credits per spreadsheet session · budget ~3 credits
