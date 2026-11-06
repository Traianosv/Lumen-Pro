// SQLite index schema (PRD 6.5). The database is a rebuildable cache over OEF
// sidecars (LIB-01, NFR-R3): nothing here is the source of truth except
// jobs, collections and volume bookmarks, which only exist in the library.
//
// Tables for later modules (ai_score, face, style_*, export_*, display_profile)
// arrive with those modules as new migrations.
import GRDB

enum LibrarySchema {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1-library") { db in
            // A folder tree the library reads originals from (internal storage,
            // an external SSD, a card). Not in PRD 6.5, which references
            // asset.volume_id without defining it (review item 2.4).
            try db.execute(sql: """
                CREATE TABLE volume (
                  id TEXT PRIMARY KEY,
                  name TEXT NOT NULL,
                  bookmark BLOB NOT NULL,
                  root_path TEXT NOT NULL,
                  is_online INTEGER NOT NULL DEFAULT 1,
                  last_seen_at REAL
                );

                CREATE TABLE job (
                  id TEXT PRIMARY KEY,
                  name TEXT NOT NULL,
                  created_at REAL NOT NULL
                );

                -- PRD 6.5 asset. path is relative to the volume root.
                -- Capture fields stay NULL until RAW/EXIF decode (RAW-01, META-01).
                CREATE TABLE asset (
                  id TEXT PRIMARY KEY,
                  volume_id TEXT NOT NULL REFERENCES volume(id) ON DELETE CASCADE,
                  path TEXT NOT NULL,
                  xxhash64 TEXT NOT NULL,
                  capture_time REAL,
                  camera TEXT,
                  lens TEXT,
                  iso INTEGER,
                  shutter REAL,
                  aperture REAL,
                  focal REAL,
                  width INTEGER,
                  height INTEGER,
                  file_type TEXT NOT NULL,
                  job_id TEXT REFERENCES job(id) ON DELETE SET NULL,
                  UNIQUE (volume_id, path)
                );
                CREATE INDEX asset_capture_time ON asset(capture_time);
                CREATE INDEX asset_camera ON asset(camera);
                CREATE INDEX asset_job ON asset(job_id);

                -- PRD 6.5 edit_state. virtual_copy_id '' = master edit.
                -- edit_json mirrors the sidecar so smart collections can filter
                -- on any edit field (LIB-02).
                CREATE TABLE edit_state (
                  asset_id TEXT NOT NULL REFERENCES asset(id) ON DELETE CASCADE,
                  virtual_copy_id TEXT NOT NULL DEFAULT '',
                  settings_hash TEXT NOT NULL,
                  updated_at REAL NOT NULL,
                  has_pixels INTEGER NOT NULL,
                  edit_json TEXT NOT NULL,
                  PRIMARY KEY (asset_id, virtual_copy_id)
                );

                -- PRD 6.5 rating (per virtual copy, as each copy has its own meta).
                CREATE TABLE rating (
                  asset_id TEXT NOT NULL,
                  virtual_copy_id TEXT NOT NULL DEFAULT '',
                  stars INTEGER NOT NULL DEFAULT 0,
                  flag TEXT NOT NULL DEFAULT 'none',
                  colour_label TEXT NOT NULL DEFAULT 'none',
                  PRIMARY KEY (asset_id, virtual_copy_id),
                  FOREIGN KEY (asset_id, virtual_copy_id)
                    REFERENCES edit_state(asset_id, virtual_copy_id) ON DELETE CASCADE
                );
                CREATE INDEX rating_stars ON rating(stars);

                -- PRD 6.5 iptc: EAV of IPTC Core and Extension fields.
                CREATE TABLE iptc (
                  asset_id TEXT NOT NULL,
                  virtual_copy_id TEXT NOT NULL DEFAULT '',
                  field TEXT NOT NULL,
                  value TEXT NOT NULL,
                  FOREIGN KEY (asset_id, virtual_copy_id)
                    REFERENCES edit_state(asset_id, virtual_copy_id) ON DELETE CASCADE
                );
                CREATE INDEX iptc_field ON iptc(field, value);

                -- PRD 6.5 keyword / asset_keyword. Hierarchy from 'A|B|C' paths.
                CREATE TABLE keyword (
                  id INTEGER PRIMARY KEY,
                  name TEXT NOT NULL,
                  parent_id INTEGER REFERENCES keyword(id) ON DELETE CASCADE,
                  synonyms TEXT NOT NULL DEFAULT '[]',
                  UNIQUE (parent_id, name)
                );
                CREATE TABLE asset_keyword (
                  asset_id TEXT NOT NULL,
                  virtual_copy_id TEXT NOT NULL DEFAULT '',
                  keyword_id INTEGER NOT NULL REFERENCES keyword(id) ON DELETE CASCADE,
                  PRIMARY KEY (asset_id, virtual_copy_id, keyword_id),
                  FOREIGN KEY (asset_id, virtual_copy_id)
                    REFERENCES edit_state(asset_id, virtual_copy_id) ON DELETE CASCADE
                );
                CREATE INDEX asset_keyword_keyword ON asset_keyword(keyword_id);

                -- PRD 6.5 collection / collection_rule; collection_item for
                -- manual collections.
                CREATE TABLE collection (
                  id TEXT PRIMARY KEY,
                  name TEXT NOT NULL,
                  job_id TEXT REFERENCES job(id) ON DELETE CASCADE,
                  is_smart INTEGER NOT NULL DEFAULT 0,
                  match_all INTEGER NOT NULL DEFAULT 1,
                  created_at REAL NOT NULL
                );
                CREATE TABLE collection_rule (
                  collection_id TEXT NOT NULL REFERENCES collection(id) ON DELETE CASCADE,
                  position INTEGER NOT NULL,
                  field TEXT NOT NULL,
                  op TEXT NOT NULL,
                  value TEXT NOT NULL,
                  PRIMARY KEY (collection_id, position)
                );
                CREATE TABLE collection_item (
                  collection_id TEXT NOT NULL REFERENCES collection(id) ON DELETE CASCADE,
                  asset_id TEXT NOT NULL,
                  virtual_copy_id TEXT NOT NULL DEFAULT '',
                  position INTEGER NOT NULL,
                  PRIMARY KEY (collection_id, asset_id, virtual_copy_id)
                );

                -- Named states (LIB-05), mirrored from edit.json snapshots[].
                CREATE TABLE snapshot (
                  asset_id TEXT NOT NULL,
                  virtual_copy_id TEXT NOT NULL DEFAULT '',
                  name TEXT NOT NULL,
                  created TEXT NOT NULL,
                  FOREIGN KEY (asset_id, virtual_copy_id)
                    REFERENCES edit_state(asset_id, virtual_copy_id) ON DELETE CASCADE
                );

                -- Full-text search (LIB-06): file name, camera, lens, keywords,
                -- IPTC text. One row per library item.
                CREATE VIRTUAL TABLE item_fts USING fts5(
                  asset_id UNINDEXED,
                  virtual_copy_id UNINDEXED,
                  text,
                  tokenize = 'unicode61 remove_diacritics 2'
                );
                """)
        }
        return migrator
    }
}
