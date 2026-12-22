/* Revert the changes made in the up migration */

BEGIN;

-- 1. Drop the `set_updated_at` triggers from every table in the `permit` schema they were added to
DO $$
DECLARE
  target RECORD;
BEGIN
  FOR target IN
    SELECT
      c.relname AS table_name,
      t.tgname AS trigger_name
    FROM
      pg_trigger t
    INNER JOIN
      pg_class c
      ON c.oid = t.tgrelid
    INNER JOIN
      pg_namespace n
      ON n.oid = c.relnamespace
    WHERE
      n.nspname = 'permit'
      AND NOT t.tgisinternal
      AND t.tgname = 'set_updated_at'
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS %I ON permit.%I', target.trigger_name, target.table_name);
  END LOOP;
END
$$;

-- 2. Drop the trigger functions
DROP FUNCTION IF EXISTS permit.set_updated_at();

-- 3. Drop the `updated_at` columns we added
ALTER TABLE permit.field DROP COLUMN IF EXISTS updated_at;
ALTER TABLE permit.licence DROP COLUMN IF EXISTS updated_at;
ALTER TABLE permit.regime DROP COLUMN IF EXISTS updated_at;
ALTER TABLE permit.status DROP COLUMN IF EXISTS updated_at;
ALTER TABLE permit.type DROP COLUMN IF EXISTS updated_at;
ALTER TABLE permit.type_fields DROP COLUMN IF EXISTS updated_at;

COMMIT;
