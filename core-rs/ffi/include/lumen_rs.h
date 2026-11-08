/*
 * lumen_rs.h — C ABI of the Rust core (OEF; later C2PA, net, crypto).
 * Same conventions as core/include/lumen.h (ADR-001):
 * - Every call returns lumen_rs_status; LUMEN_RS_OK is 0. On failure,
 *   lumen_rs_last_error() returns a message for the calling thread.
 * - Strings in are NUL-terminated UTF-8. Strings out are allocated by the
 *   library and must be released with lumen_rs_string_free().
 * - All functions are thread-safe. Panics never cross this boundary.
 * - JSON in and out follows spec/oef/schema.json (OEF calls) or the
 *   shapes documented per function (ingest calls).
 */
#ifndef LUMEN_RS_H
#define LUMEN_RS_H

#ifdef __cplusplus
extern "C" {
#endif

typedef enum lumen_rs_status {
  LUMEN_RS_OK = 0,
  LUMEN_RS_E_INVALID_ARGUMENT = 1, /* NULL pointer or invalid UTF-8 */
  LUMEN_RS_E_IO = 2,               /* file system error */
  LUMEN_RS_E_INVALID_JSON = 3,     /* not JSON, or JSON of the wrong shape */
  LUMEN_RS_E_SCHEMA = 4,           /* violates spec/oef/schema.json */
  LUMEN_RS_E_UNSUPPORTED_VERSION = 5,
  LUMEN_RS_E_CORRUPT = 6,          /* corrupt history.jsonl */
  LUMEN_RS_E_WOULD_TOUCH_ORIGINAL = 7, /* NFR-R1 guard */
  LUMEN_RS_E_SOURCE_LOST = 8,      /* ingest source unreadable, e.g. card removed (PRD 7.7) */
  LUMEN_RS_E_INTERNAL = 99
} lumen_rs_status;

/* OEF version written by this build, e.g. "1.0". Static; never free it. */
const char* lumen_rs_oef_version(void);

/* Message for the last failed call on this thread, or "". Valid until the
 * next lumen_rs_* call on the same thread. */
const char* lumen_rs_last_error(void);

/* Releases a string returned through an out parameter. NULL is a no-op. */
void lumen_rs_string_free(char* s);

/* Sidecar package folder for an original: "/x/IMG_0001.CR3" -> "/x/IMG_0001.lumen". */
lumen_rs_status lumen_rs_oef_package_dir(const char* original_path, char** out_path);

/* Validates an edit.json document. */
lumen_rs_status lumen_rs_oef_validate(const char* edit_json);

/* Reads the master edit (or a virtual copy when copy_id is not NULL) of an
 * original. The JSON is migrated and validated. */
lumen_rs_status lumen_rs_oef_read_edit(const char* original_path, const char* copy_id,
                                       char** out_edit_json);

/* Validates and atomically writes the master edit (copy_id NULL) or a virtual
 * copy, creating the package folder if needed. Never writes the original. */
lumen_rs_status lumen_rs_oef_write_edit(const char* original_path, const char* copy_id,
                                        const char* edit_json);

/* Appends one history.jsonl entry (validated, fsynced). */
lumen_rs_status lumen_rs_oef_append_history(const char* original_path, const char* entry_json);

/* All history entries as a JSON array. */
lumen_rs_status lumen_rs_oef_read_history(const char* original_path, char** out_json);

/* Index rows for a package folder (master edit + every virtual copy) as a
 * JSON array of objects: asset_id, source, xxhash64, virtual_copy_id,
 * settings_hash, has_pixels, stars, flag, color_label, keywords, edit (the
 * whole edit document). */
lumen_rs_status lumen_rs_oef_index_package(const char* package_dir, char** out_json);

/* XXH64 (seed 0) of a file's bytes, as 16 lower-case hex digits (ING-04). */
lumen_rs_status lumen_rs_xxhash64_file(const char* path, char** out_hex);

/* --- Ingest (PRD 4.1, ING-04, ING-05; core-rs/ingest) ------------------- */

/* Copies source_path to every path in destinations_json (a JSON array of
 * absolute paths) at once, hashing with XXH64 while reading. Each copy is
 * fsynced, read back and compared before it gets its final name; a different
 * existing file is never overwritten. The source is opened read-only.
 * Report JSON: {"bytes":N,"xxhash64":"16 hex","destinations":[{"status":
 * "verified"|"already_present"|"checksum_mismatch"|"exists"|"failed",
 * "path":"..", ("expected","actual" | "message")}]}, in input order.
 * Returns LUMEN_RS_E_SOURCE_LOST if the source cannot be read to the end
 * (no partial file is left anywhere). */
lumen_rs_status lumen_rs_ingest_copy(const char* source_path, const char* destinations_json,
                                     char** out_report_json);

/* {"size":N,"mtime_ms":N} of a source file; journal entries match on it. */
lumen_rs_status lumen_rs_ingest_source_stamp(const char* source_path, char** out_json);

/* Entries of the resume journal at journal_path (JSON Lines; created if
 * missing) as a JSON array of {"source","size","mtime_ms","xxhash64",
 * "destinations":[..],"state":"verified"|"failed"}. A torn last line from a
 * crash is ignored; any other bad line gives LUMEN_RS_E_CORRUPT. */
lumen_rs_status lumen_rs_ingest_journal_load(const char* journal_path, char** out_json);

/* Appends and fsyncs the outcome of copying source_path (keyed by
 * source_key, normally its path relative to the card root), from a report
 * returned by lumen_rs_ingest_copy. State is "verified" only when every
 * destination verified. */
lumen_rs_status lumen_rs_ingest_journal_record(const char* journal_path, const char* source_key,
                                               const char* source_path, const char* report_json);

#ifdef __cplusplus
}
#endif

#endif /* LUMEN_RS_H */
