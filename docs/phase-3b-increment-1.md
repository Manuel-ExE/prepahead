# Phase 3B Increment 1 — Offline Bookmarks

This increment adds schema version 7 and an offline `question_bookmarks` table. A bookmark stores only the stable question ID plus `createdAtMs` and `updatedAtMs`; question content remains in the question pack.

Bookmark creation is idempotent: repeating the operation preserves `createdAtMs` and updates `updatedAtMs`. Removing a missing bookmark is a no-op. The table deliberately has no cascading foreign key. Pack synchronization does not remove ordinary question rows, and a bookmark is retained even if its question is temporarily absent from an incoming pack. The Saved screen displays only bookmark rows whose question content is currently available.

Account switching follows the existing single-active-account architecture. Clearing the active local account removes its bookmarks together with its sessions and answers while retaining remembered account slots. Returning to an account restores its bookmarks through that account's UID-owned cloud snapshot.

Cloud snapshots contain a `bookmarks` list with question IDs and timestamps. Snapshots from before schema 7 omit that field; omission preserves local bookmarks rather than deleting them. When the existing revision protocol selects remote records, the remote bookmark set replaces the local bookmark set deterministically. When local records are preferred because the remote revision is unchanged, the local set is retained. Bookmark changes increment the shared local cloud-data generation, so failed uploads leave the local rows and pending generation intact. The existing 900,000-byte cloud payload limit remains enforced by `CloudSyncService`.

Collections, attempt history, mastery, revision scheduling, and other Phase 3B work are intentionally outside this increment.
