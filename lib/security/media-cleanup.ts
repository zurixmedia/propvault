type OperationResult = { error: unknown | null };

export type MediaCleanupResult =
  | "lookup-failed"
  | "referenced-marker-cleared"
  | "marker-delete-failed"
  | "object-remove-failed"
  | "object-removed";

/** Keep live metadata from ever being deleted by a stale upload-recovery marker. */
export async function reconcileMediaCleanup(options: {
  hasMetadata: () => Promise<{ exists: boolean; error: unknown | null }>;
  removeObject: () => Promise<OperationResult>;
  deleteMarker: () => Promise<OperationResult>;
}): Promise<MediaCleanupResult> {
  let reference: { exists: boolean; error: unknown | null };
  try {
    reference = await options.hasMetadata();
  } catch {
    return "lookup-failed";
  }
  if (reference.error) return "lookup-failed";

  if (reference.exists) {
    try {
      const markerResult = await options.deleteMarker();
      return markerResult.error ? "marker-delete-failed" : "referenced-marker-cleared";
    } catch {
      return "marker-delete-failed";
    }
  }

  try {
    const removeResult = await options.removeObject();
    if (removeResult.error) return "object-remove-failed";
  } catch {
    return "object-remove-failed";
  }

  try {
    const markerResult = await options.deleteMarker();
    return markerResult.error ? "marker-delete-failed" : "object-removed";
  } catch {
    return "marker-delete-failed";
  }
}
