# SyncKit

Offline-first sync for Flutter and Supabase.

Save data locally, keep working with no internet, and let SyncKit send your
changes to Supabase when the connection comes back. Changes made on other
devices are pulled down, and conflicts are resolved with last-write-wins.

## Features

- Local store that survives app restarts (`FileStore`)
- Queue of changes made while offline, sent in order
- Push and pull sync with Supabase
- Last-write-wins conflict handling (also enforced on the server)
- Deletes sync across devices
- Retry safe: if the network drops mid-sync, the rest stays queued

## Install

```yaml
dependencies:
  synckit:
    git:
      url: https://github.com/abdulbasit774/synckit.git
```

## Supabase setup

Run this once in the Supabase SQL editor:

```sql
create sequence if not exists public.synckit_seq;

create table public.synckit_records (
  table_name text not null,
  record_id text not null,
  data jsonb,
  updated_at bigint not null,
  deleted boolean not null default false,
  server_seq bigint not null default nextval('public.synckit_seq'),
  primary key (table_name, record_id)
);

create index on public.synckit_records (server_seq);

create or replace function public.synckit_guard()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and new.updated_at < old.updated_at then
    return null; -- older write loses
  end if;
  new.server_seq := nextval('public.synckit_seq');
  return new;
end;
$$;

create trigger synckit_guard
  before insert or update on public.synckit_records
  for each row execute function public.synckit_guard();

alter table public.synckit_records enable row level security;

-- Example policy: any signed-in user can read and write.
-- Tighten this before production (see Limitations).
create policy "synckit authenticated access"
  on public.synckit_records
  for all
  to authenticated
  using (true)
  with check (true);
```

## Usage

```dart
import 'package:synckit/synckit.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final kit = SyncKit(
  store: FileStore('${appDocsDir.path}/synckit.json'),
  remote: SupabaseRemote(Supabase.instance.client),
);

// Works offline. Syncs right away when online.
await kit.save('attendance', 'student-1', {'present': true});

await kit.delete('attendance', 'student-1');

final row = await kit.get('attendance', 'student-1');
final rows = await kit.all('attendance');

// Call this when the connection comes back (for example from a
// connectivity_plus listener) or on a timer.
await kit.sync();
```

`kit.pendingCount()` tells you how many changes are waiting, and
`kit.lastError` holds the last sync error (or null).

## How conflicts work

Every change carries the device time it was made. The newest change wins,
both on the server (a trigger ignores older writes) and on the device
(newer cloud data replaces older local data).

## Limitations (v0.1)

- Conflict decisions use device clocks. A phone with a wrong clock can win
  or lose when it should not.
- All records share one table and are not separated per user. Add a
  `user_id` column and stricter row level security before production.
- `FileStore` keeps everything in one JSON file, which suits small and
  medium data sets. It does not run on Flutter web.
- No realtime updates yet. Pull happens when you call `sync()`.

## License

MIT