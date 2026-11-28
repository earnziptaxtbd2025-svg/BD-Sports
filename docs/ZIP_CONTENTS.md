# What is inside the zip

637 files, 3.41 MB unpacked (the zip itself is smaller because it is compressed).
File managers count folders and hidden files differently, so their numbers can differ from
this list.

| Folder | Files | Size |
|---|---|---|
| `(root files)` | 5 | 9 KB |
| `.github` | 7 | 13 KB |
| `assets` | 1 | 1 KB |
| `docs` | 28 | 136 KB |
| `lib` | 347 | 1823 KB |
| `packages/bsp_knockout_core` | 9 | 32 KB |
| `packages/bsp_knockout_server` | 23 | 139 KB |
| `packages/bsp_knockout_ui` | 11 | 64 KB |
| `packages/bsp_notifications_app` | 13 | 51 KB |
| `packages/cricket_points_table` | 23 | 103 KB |
| `qa` | 25 | 180 KB |
| `services/football_points_table_server` | 25 | 141 KB |
| `services/notifications_server` | 12 | 85 KB |
| `supabase` | 11 | 171 KB |
| `test` | 74 | 445 KB |
| `tool` | 4 | 43 KB |
| `tools` | 5 | 25 KB |
| `web_public` | 14 | 36 KB |

## Compared with the earlier zip (BD-Sports-step1-16-merged.zip: 579 files)

* Nothing was removed from `lib/`, `test/`, `supabase/`, `docs/`, `qa/`, `tool/`, `tools/`,
  `web_public/` or `.github/`.
* 90 files were removed on purpose: the Node.js, Python and React copies of Steps 1.10 to 1.13
  and 1.15 (folder `backend_reference/`). Your Dart versions replace them.
* 148 files were added: `packages/` and `services/` (your Dart versions of 1.10 to 1.13),
  `lib/features/safety` (1.15), the football table on the phone, the knockout, notification
  and cricket screens, two workflows and five docs.
