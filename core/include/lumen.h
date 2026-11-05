/*
 * lumen.h — stable C ABI of the Lumen Pro core engine (PRD 6.1, ADR-001).
 *
 * Rules:
 * - Plain C only. No C++ types, no exceptions cross this boundary.
 * - Every engine object is an opaque handle with explicit create/destroy.
 * - Every fallible call returns lumen_status. LUMEN_OK is 0. On failure,
 *   lumen_last_error() returns a message for the calling thread.
 * - Thread safety is stated per function.
 */
#ifndef LUMEN_H
#define LUMEN_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define LUMEN_ABI_VERSION 1

typedef enum lumen_status {
  LUMEN_OK = 0,
  LUMEN_E_INVALID_ARGUMENT = 1,
  LUMEN_E_OUT_OF_MEMORY = 2,
  LUMEN_E_INVALID_STATE = 3,
  LUMEN_E_INTERNAL = 99
} lumen_status;

typedef struct lumen_engine lumen_engine;
typedef struct lumen_image lumen_image;
typedef struct lumen_render_job lumen_render_job;

/* --- Library ----------------------------------------------------------------
 */

/* Engine version string, e.g. "0.1.0". Static storage; never free it.
 * Thread-safe. */
const char *lumen_version(void);

/* ABI version this library was built with (LUMEN_ABI_VERSION). Thread-safe. */
int32_t lumen_abi_version(void);

/* Message for the last failed call on the calling thread, or "" if none.
 * Valid until the next lumen_* call on the same thread. Thread-safe
 * (storage is thread-local). */
const char *lumen_last_error(void);

/* --- Engine -----------------------------------------------------------------
 */

/* Creates an engine. *out receives the handle. Thread-safe. */
lumen_status lumen_engine_create(lumen_engine **out);

/* Destroys an engine. NULL is a no-op. All images and jobs created from it
 * must be destroyed first; otherwise returns LUMEN_E_INVALID_STATE and the
 * engine is left intact. Not safe to call concurrently with other calls on
 * the same engine. */
lumen_status lumen_engine_destroy(lumen_engine *engine);

/* Number of live images plus jobs owned by the engine. Thread-safe. */
lumen_status lumen_engine_live_objects(const lumen_engine *engine,
                                       uint64_t *out);

/* --- Images -----------------------------------------------------------------
 */

/* Creates a zero-filled 32-bit float image, 'channels' interleaved (1, 3 or 4).
 * width and height: 1..65535. Thread-safe for a shared engine. */
lumen_status lumen_image_create(lumen_engine *engine, uint32_t width,
                                uint32_t height, uint32_t channels,
                                lumen_image **out);

/* Destroys an image. NULL is a no-op. Safe to call from any thread, but not
 * concurrently with other calls on the same image. */
lumen_status lumen_image_destroy(lumen_image *image);

/* Image dimensions. Any out pointer may be NULL. Thread-safe. */
lumen_status lumen_image_info(const lumen_image *image, uint32_t *width,
                              uint32_t *height, uint32_t *channels);

/* Pointer to the float pixel buffer (width*height*channels floats), owned by
 * the image. Writes are not synchronised; callers own exclusive access. */
lumen_status lumen_image_pixels(lumen_image *image, float **out);

/* --- Render jobs ------------------------------------------------------------
 */

/* Creates a render job reading from 'source'. The source must outlive the job.
 * Thread-safe for a shared engine. */
lumen_status lumen_render_job_create(lumen_engine *engine,
                                     const lumen_image *source,
                                     lumen_render_job **out);

/* Runs the job synchronously and writes the result into 'dest', which must
 * match the source dimensions. The pipeline is currently the identity
 * transform (PRD 6.3 stages land in Phase 2). Not safe to run the same job
 * concurrently. */
lumen_status lumen_render_job_run(lumen_render_job *job, lumen_image *dest);

/* Destroys a render job. NULL is a no-op. */
lumen_status lumen_render_job_destroy(lumen_render_job *job);

#ifdef __cplusplus
}
#endif

#endif /* LUMEN_H */
