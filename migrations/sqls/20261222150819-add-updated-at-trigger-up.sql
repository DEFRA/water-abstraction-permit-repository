/*
  Currently, keeping a record's 'last updated' timestamp correct relies on every bit of code (and every data fix) that
  updates it remembering to also set `date_updated`. When this is missed the timestamp becomes inaccurate.

  To resolve this, we are moving the responsibility to the database. This migration

  - adds an `updated_at` column to the tables in the `permit` schema that are missing one (all of them)
  - creates a trigger function for each of the 'updated_at' columns we are going to create
  - adds a `BEFORE UPDATE` trigger to every table in the `permit` schema (except those we have chosen to exclude) that
    sets the relevant column to the current timestamp whenever a record is updated

  If an update explicitly sets the 'last updated' column, for example, a data fix that needs it to be a specific value,
  the trigger will leave that value as is.
*/

BEGIN;

-- 1. Add an `updated_at` column to the tables that don't have a 'last updated' column
ALTER TABLE permit.field ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE permit.licence ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE permit.regime ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE permit.status ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE permit.type ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE permit.type_fields ADD COLUMN updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;

-- 2. Create a trigger function for each of the 'updated_at' columns. If the column is unchanged we assume
-- the update didn't set it, so we set it to now. Otherwise, we keep the value the update explicitly set.
CREATE OR REPLACE FUNCTION permit.set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.updated_at IS NOT DISTINCT FROM OLD.updated_at THEN
    NEW.updated_at := NOW();
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- 3. Add a trigger to each table in the `permit` schema that has a 'last updated' column, excluding those we don't want
-- one on. The trigger is named after the column, for example, `set_updated_at`, and calls the matching function.
DO $$
DECLARE
  target RECORD;
BEGIN
  FOR target IN
    SELECT
      c.table_name
    FROM
      information_schema.columns c
    INNER JOIN
      information_schema.tables t
      ON t.table_schema = c.table_schema
      AND t.table_name = c.table_name
    WHERE
      c.table_schema = 'permit'
      AND t.table_type = 'BASE TABLE'
      AND c.column_name = 'updated_at'
      AND c.table_name <> 'migrations'
  LOOP
    EXECUTE format(
      'CREATE TRIGGER set_updated_at BEFORE UPDATE ON permit.%I FOR EACH ROW EXECUTE FUNCTION permit.set_updated_at()',
      target.table_name
    );
  END LOOP;
END
$$;

COMMIT;
