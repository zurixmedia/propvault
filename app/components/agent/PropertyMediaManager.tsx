"use client";

import Image from "next/image";
import { useState, type ChangeEvent, type FormEvent } from "react";

export type ManagedImage = { id: string; altText: string | null; displayOrder: number; createdAt: string; url: string | null };
export type ManagedDocument = { id: string; documentType: string; documentName: string; visibility: "PRIVATE" | "PUBLIC"; createdAt: string; url: string | null };
export type ManagedCleanup = { id: string; reason: string; createdAt: string };

const inputClass = "mt-2 min-h-11 w-full rounded-lg border border-[#d9d4c9] bg-white px-3 text-sm text-[#172f35] outline-none focus-visible:border-[#8d6b12] focus-visible:ring-2 focus-visible:ring-[#c8a94c]/40";

export default function PropertyMediaManager({
  propertyId,
  initialImages,
  initialDocuments,
  initialCleanup,
}: {
  propertyId: string;
  initialImages: ManagedImage[];
  initialDocuments: ManagedDocument[];
  initialCleanup: ManagedCleanup[];
}) {
  const [images, setImages] = useState(initialImages);
  const [documents, setDocuments] = useState(initialDocuments);
  const [cleanupItems, setCleanupItems] = useState(initialCleanup);
  const [imageFile, setImageFile] = useState<File | null>(null);
  const [documentFile, setDocumentFile] = useState<File | null>(null);
  const [altText, setAltText] = useState("");
  const [documentType, setDocumentType] = useState("");
  const [visibility, setVisibility] = useState<"PRIVATE" | "PUBLIC">("PRIVATE");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");

  const api = `/api/agent/properties/${propertyId}/media`;

  function onImageChange(event: ChangeEvent<HTMLInputElement>) { setImageFile(event.target.files?.[0] ?? null); }
  function onDocumentChange(event: ChangeEvent<HTMLInputElement>) { setDocumentFile(event.target.files?.[0] ?? null); }

  async function upload(event: FormEvent<HTMLFormElement>, kind: "image" | "document") {
    event.preventDefault();
    const formElement = event.currentTarget;
    setBusy(true); setError(""); setMessage("");
    const selectedFile = kind === "image" ? imageFile : documentFile;
    if (!selectedFile) { setError("Choose a file first."); setBusy(false); return; }
    const body = new FormData();
    body.set("file", selectedFile);
    if (kind === "image") body.set("alt_text", altText);
    else {
      body.set("document_type", documentType);
      body.set("visibility", visibility);
    }
    try {
      const response = await fetch(`${api}/${kind}`, { method: "POST", body });
      const result = await response.json() as { media?: ManagedImage | ManagedDocument; error?: string };
      if (!response.ok || !result.media) throw new Error(result.error || "The file could not be uploaded.");
      if (kind === "image") {
        setImages((current) => [...current, result.media as ManagedImage]);
        setImageFile(null); setAltText("");
      } else {
        setDocuments((current) => [result.media as ManagedDocument, ...current]);
        setDocumentFile(null); setDocumentType(""); setVisibility("PRIVATE");
      }
      formElement.reset();
      setMessage(kind === "image" && !(result.media as ManagedImage).url
        ? "Image uploaded. Its preview link is unavailable right now; refresh to try again."
        : kind === "image" ? "Image uploaded." : "Document uploaded.");
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "The file could not be uploaded.");
    } finally { setBusy(false); }
  }

  async function remove(kind: "image" | "document", mediaId: string) {
    setBusy(true); setError(""); setMessage("");
    try {
      const response = await fetch(`${api}/${kind}`, {
        method: "DELETE",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ mediaId }),
      });
      const result = await response.json() as { error?: string };
      if (!response.ok) throw new Error(result.error || "The file could not be removed.");
      if (kind === "image") setImages((current) => current.filter((item) => item.id !== mediaId));
      else setDocuments((current) => current.filter((item) => item.id !== mediaId));
      setMessage("File removed.");
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "The file could not be removed.");
    } finally { setBusy(false); }
  }

  async function retryCleanup(cleanupId: string) {
    setBusy(true); setError(""); setMessage("");
    try {
      const response = await fetch(`${api}/cleanup`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ mediaId: cleanupId }),
      });
      const result = await response.json() as { error?: string };
      if (!response.ok) throw new Error(result.error || "Storage cleanup could not be completed.");
      setCleanupItems((current) => current.filter((item) => item.id !== cleanupId));
      setMessage("Pending storage cleanup completed.");
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "Storage cleanup could not be completed.");
    } finally { setBusy(false); }
  }

  return (
    <section aria-labelledby="media-title" className="mt-10 border-t border-[#e7e2d8] pt-8 sm:pt-10">
      <div className="max-w-2xl">
        <p className="text-xs font-semibold uppercase tracking-[0.16em] text-[#806316]">Property media</p>
        <h2 id="media-title" className="mt-2 font-display text-2xl font-semibold text-[#172f35]">Images and documents</h2>
        <p className="mt-2 text-sm leading-6 text-[#58676a]">Files are stored privately. Public documents appear on a published listing only after its disclosure is verified.</p>
      </div>

      {(message || error) && <p role={error ? "alert" : "status"} className={`mt-5 rounded-lg border px-4 py-3 text-sm ${error ? "border-red-200 bg-red-50 text-red-800" : "border-[#c9d9c8] bg-[#f0f6ee] text-[#355640]"}`}>{error || message}</p>}

      {cleanupItems.length > 0 && <div className="mt-5 rounded-xl border border-[#eadfbf] bg-[#fff8e6] p-4">
        <h3 className="text-sm font-semibold text-[#665528]">Storage cleanup needs attention</h3>
        <p className="mt-1 text-xs leading-5 text-[#665528]">A previous file operation could not confirm that its storage object was removed. Retry cleanup for this listing.</p>
        <ul className="mt-3 space-y-2">{cleanupItems.map((item) => <li key={item.id} className="flex flex-wrap items-center justify-between gap-3 rounded-lg bg-white/70 px-3 py-2"><span className="text-xs text-[#58676a]">{item.reason.replace(/_/g, " ").toLowerCase()}</span><button type="button" disabled={busy} onClick={() => retryCleanup(item.id)} className="min-h-10 rounded-md px-3 text-xs font-semibold text-[#725810] underline underline-offset-2 focus-visible:outline-2 focus-visible:outline-[#9b7618] disabled:opacity-50">Retry cleanup</button></li>)}</ul>
      </div>}

      <div className="mt-6 grid gap-5 lg:grid-cols-2">
        <form onSubmit={(event) => upload(event, "image")} className="rounded-2xl border border-[#e4dfd5] bg-white p-5 sm:p-6">
          <h3 className="font-display text-xl font-semibold text-[#172f35]">Property photographs</h3>
          <p className="mt-1 text-xs leading-5 text-[#68777a]">JPEG, PNG or WebP · up to 8 MB each</p>
          <label className="mt-4 block text-sm font-medium text-[#263c42]">Choose image
            <input className={`${inputClass} file:mr-3 file:rounded-md file:border-0 file:bg-[#f3efe5] file:px-3 file:py-2`} type="file" accept="image/jpeg,image/png,image/webp" onChange={onImageChange} required />
          </label>
          <label className="mt-4 block text-sm font-medium text-[#263c42]">Image description <span className="font-normal text-[#68777a]">(optional)</span>
            <input className={inputClass} value={altText} onChange={(event) => setAltText(event.target.value)} maxLength={250} />
          </label>
          <button disabled={busy} className="mt-5 inline-flex min-h-11 w-full items-center justify-center rounded-lg bg-[#0b1f26] px-4 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">{busy ? "Working…" : "Upload image"}</button>
          <ul className="mt-5 space-y-3">
            {images.map((image) => <li key={image.id} className="flex items-center gap-3 rounded-xl bg-[#faf9f5] p-3">
              <div className="relative h-16 w-20 shrink-0 overflow-hidden rounded-lg bg-[#ece9e1]">
                {image.url ? <Image src={image.url} alt={image.altText || "Property photograph"} fill unoptimized sizes="80px" className="object-cover" /> : <span className="flex h-full items-center justify-center px-1 text-center text-[10px] text-[#58676a]">Preview unavailable</span>}
              </div>
              <p className="min-w-0 flex-1 truncate text-xs text-[#58676a]">{image.altText || "No image description"}</p>
              <button type="button" disabled={busy} onClick={() => remove("image", image.id)} className="min-h-10 rounded-md px-3 text-xs font-semibold text-[#80413d] underline underline-offset-2 focus-visible:outline-2 focus-visible:outline-[#9b7618] disabled:opacity-50">Remove</button>
            </li>)}
          </ul>
        </form>

        <form onSubmit={(event) => upload(event, "document")} className="rounded-2xl border border-[#e4dfd5] bg-white p-5 sm:p-6">
          <h3 className="font-display text-xl font-semibold text-[#172f35]">Property documents</h3>
          <p className="mt-1 text-xs leading-5 text-[#68777a]">PDF only · up to 15 MB each · private by default</p>
          <label className="mt-4 block text-sm font-medium text-[#263c42]">Choose PDF
            <input className={`${inputClass} file:mr-3 file:rounded-md file:border-0 file:bg-[#f3efe5] file:px-3 file:py-2`} type="file" accept="application/pdf,.pdf" onChange={onDocumentChange} required />
          </label>
          <label className="mt-4 block text-sm font-medium text-[#263c42]">Document category
            <input className={inputClass} value={documentType} onChange={(event) => setDocumentType(event.target.value)} maxLength={100} required placeholder="For example, property disclosure" />
          </label>
          <label className="mt-4 block text-sm font-medium text-[#263c42]">Visibility
            <select className={inputClass} value={visibility} onChange={(event) => setVisibility(event.target.value as "PRIVATE" | "PUBLIC")}>
              <option value="PRIVATE">Private — agent only</option>
              <option value="PUBLIC">Public — shown only when eligible</option>
            </select>
          </label>
          <button disabled={busy} className="mt-5 inline-flex min-h-11 w-full items-center justify-center rounded-lg bg-[#0b1f26] px-4 text-sm font-semibold text-white transition-colors hover:bg-[#183b44] focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-[#9b7618] disabled:cursor-wait disabled:opacity-60">{busy ? "Working…" : "Upload document"}</button>
          <ul className="mt-5 divide-y divide-[#efede7]">
            {documents.map((document) => <li key={document.id} className="flex items-center gap-3 py-3">
              <div className="min-w-0 flex-1"><p className="truncate text-sm font-medium text-[#263c42]">{document.documentName}</p><p className="mt-1 text-xs text-[#748084]">{document.documentType} · {document.visibility === "PRIVATE" ? "Private" : "Public if eligible"}</p></div>
              {document.url && <a href={document.url} target="_blank" rel="noreferrer" className="inline-flex min-h-10 items-center rounded-md px-2 text-xs font-semibold text-[#365c49] underline underline-offset-2 focus-visible:outline-2 focus-visible:outline-[#9b7618]">View</a>}
              <button type="button" disabled={busy} onClick={() => remove("document", document.id)} className="min-h-10 rounded-md px-3 text-xs font-semibold text-[#80413d] underline underline-offset-2 focus-visible:outline-2 focus-visible:outline-[#9b7618] disabled:opacity-50">Remove</button>
            </li>)}
          </ul>
        </form>
      </div>
    </section>
  );
}
