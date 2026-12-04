-- Extra listing categories used by the quick category tabs.
-- Apply after 20261201_property_features.sql.

alter table public.properties
  drop constraint if exists properties_property_type_check;

alter table public.properties
  add constraint properties_property_type_check
  check (property_type in (
    'apartment', 'villa', 'farm', 'house', 'land', 'shop',
    'office', 'warehouse', 'under_construction', 'other'
  ));
