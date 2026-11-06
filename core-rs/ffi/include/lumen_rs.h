/*
 * lumen_rs.h — C ABI of the Rust core (OEF; later C2PA, net, crypto).
 * Same conventions as core/include/lumen.h (ADR-001):
 * - Every call returns lumen_rs_status; LUMEN_RS_OK is 0. On failure,
 *   lumen_rs_last_error() returns a message for the calling thread.
 * - Strings in are NUL-terminated UTF-8. Strings out are allocated by the
 *   library and must be released with lumen_rs_string_free().
 * - All functions are thread-safe. Panics never cross this boundary.
 * - JSON in and out follows spec/oef/schema.json.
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

#ifdef __cplusplus
}
#endif

#endif /* LUMEN_RS_H */
