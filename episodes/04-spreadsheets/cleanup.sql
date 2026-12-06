/* =============================================================================
   SNOWFLAKE AI, HANDS-ON · EPISODE 4 · CLEANUP
   Removes everything setup.sql created for this episode, and nothing else.

   How to run : Snowsight > SQL worksheet > paste > Run All (seconds).
   Run as     : a user who can use ACCOUNTADMIN.
   Keeps      : SNOWBREW_LAB, MCP_LAB_ROLE and MCP_LAB_WH, so Episodes 1-3 keep working.
   Before you run it: anyone signed in to CoCo in Excel or Sheets with this lab's
   OAuth client gets signed out, and connected tables can no longer refresh.
============================================================================= */


/* -----------------------------------------------------------------------------
   STEP 1 · The episode's data                     role: MCP_LAB_ROLE · seconds
   What happens: drops the SHEETS schema: the 4 tables, the store-region lookup,
   the row access and masking policies, and the SNOWBREW_FINANCE semantic view.
----------------------------------------------------------------------------- */
USE ROLE MCP_LAB_ROLE;
DROP SCHEMA IF EXISTS SNOWBREW_LAB.SHEETS;


/* -----------------------------------------------------------------------------
   STEP 2 · Sign-in and business roles                 role: ACCOUNTADMIN · seconds
   What happens: drops the OAuth client both add-ins used, and the two business
   roles (Finance, APAC manager).
----------------------------------------------------------------------------- */
USE ROLE ACCOUNTADMIN;
DROP SECURITY INTEGRATION IF EXISTS SNOWBREW_COCO_SHEETS_OAUTH;
DROP ROLE IF EXISTS SNOWBREW_FINANCE_ROLE;
DROP ROLE IF EXISTS SNOWBREW_APAC_MANAGER_ROLE;


/* -----------------------------------------------------------------------------
   STEP 3 · Check                                      role: ACCOUNTADMIN · seconds
   Expected: 0 schemas, 0 integrations, 0 roles left from this episode.
----------------------------------------------------------------------------- */
SHOW SCHEMAS LIKE 'SHEETS' IN DATABASE SNOWBREW_LAB;
SHOW SECURITY INTEGRATIONS LIKE 'SNOWBREW_COCO_SHEETS_OAUTH';
SHOW ROLES LIKE 'SNOWBREW_%_ROLE';

/* -----------------------------------------------------------------------------
   Also remove the add-ins (on your own computer, not in Snowflake):
   - Excel (Windows PowerShell):
       Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Office\16.0\WEF\Developer" -Name "SnowflakeCoCo"
   - Google Sheets: Extensions > Add-ons > Manage add-ons, then uninstall Snowflake CoCo
----------------------------------------------------------------------------- */
