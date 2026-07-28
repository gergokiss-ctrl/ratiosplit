"use client";

import { useEffect, useMemo, useState } from "react";

type AutoStatus = {
  ok: boolean;
  config?: { enabled?: boolean; backupDir?: string; backupDirMounted?: boolean; timeHHMM?: string | null; retentionDays?: string; maxFiles?: string };
  status?: { lastRunAtBudapest?: string; nextRunAtBudapest?: string; lastBackupFileName?: string; lastBackupSizeBytes?: number; lastRunReason?: string; lastError?: string | null } | null;
  checkedAtBudapest?: string;
};
type AutoFiles = { ok: boolean; backupDir: string; exists: boolean; files: { name: string; sizeBytes: number; modifiedAtBudapest: string }[] };
type OpenState = { status: boolean; files: boolean; downloads: boolean };
const STORAGE_KEY = "rs-backup-dashboard-state";

function size(bytes?: number) {
  if (!bytes && bytes !== 0) return "-";
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${Math.round(bytes / 1024)} KB`;
  return `${(bytes / 1024 / 1024).toFixed(1)} MB`;
}
function loadState(): OpenState {
  if (typeof window === "undefined") return { status: true, files: true, downloads: false };
  try { return { status: true, files: true, downloads: false, ...JSON.parse(localStorage.getItem(STORAGE_KEY) || "{}") }; }
  catch { return { status: true, files: true, downloads: false }; }
}

export default function BackupDashboardPage() {
  const [status, setStatus] = useState<AutoStatus | null>(null);
  const [files, setFiles] = useState<AutoFiles | null>(null);
  const [message, setMessage] = useState("");
  const [open, setOpen] = useState<OpenState>({ status: true, files: true, downloads: false });
  const [ready, setReady] = useState(false);

  async function load() {
    setMessage("");
    try {
      const [statusRes, filesRes] = await Promise.all([fetch("/api/backup/auto-status"), fetch("/api/backup/auto-files")]);
      setStatus(await statusRes.json()); setFiles(await filesRes.json());
    } catch { setMessage("Could not load backup status."); }
  }
  useEffect(() => { setOpen(loadState()); setReady(true); load(); }, []);
  useEffect(() => { if (ready) localStorage.setItem(STORAGE_KEY, JSON.stringify(open)); }, [open, ready]);
  const latestFiles = useMemo(() => files?.files ?? [], [files]);
  const toggle = (key: keyof OpenState) => setOpen((value) => ({ ...value, [key]: !value[key] }));

  return <main className="shell">
    <header className="header"><div><h1 className="h-title">Backup dashboard</h1></div><div className="action-row"><a className="btn secondary" href="/">Back</a><button className="btn secondary" onClick={load}>Refresh</button></div></header>
    {message && <div className="notice" style={{marginTop:8}}>{message}</div>}
    <section className="dashboard-stack">
      <div className="card section-card"><button className="section-head" onClick={()=>toggle("status")}><div><div className="section-title">Automatic backup</div><div className="section-summary">{status?.config?.enabled?"Enabled":"Disabled"} · {status?.config?.timeHHMM??"Interval mode"}</div></div><span className="chevron">{open.status?"-":"+"}</span></button>{open.status&&<div className="section-body"><div className="review-grid"><div className="summary-card"><h3>Configuration</h3><div className="summary-row"><span>Folder</span><strong>{status?.config?.backupDir??"-"}</strong></div><div className="summary-row"><span>Mounted</span><strong>{status?.config?.backupDirMounted?"Yes":"No"}</strong></div><div className="summary-row"><span>Retention</span><strong>{status?.config?.retentionDays??"-"} days / {status?.config?.maxFiles??"-"} files</strong></div></div><div className="summary-card"><h3>Last / next run</h3><div className="summary-row"><span>Last</span><strong>{status?.status?.lastRunAtBudapest??"Not yet"}</strong></div><div className="summary-row"><span>File</span><strong>{status?.status?.lastBackupFileName??"-"}</strong></div><div className="summary-row"><span>Size</span><strong>{size(status?.status?.lastBackupSizeBytes)}</strong></div><div className="summary-row"><span>Next</span><strong>{status?.status?.nextRunAtBudapest??"-"}</strong></div></div></div>{status?.status?.lastError&&<div className="notice" style={{marginTop:10}}>{status.status.lastError}</div>}</div>}</div>
      <div className="card section-card"><button className="section-head" onClick={()=>toggle("files")}><div><div className="section-title">Recent backup files</div><div className="section-summary">{latestFiles.length} file(s)</div></div><span className="chevron">{open.files?"-":"+"}</span></button>{open.files&&<div className="section-body"><div className="expense-list">{latestFiles.map(file=><div className="expense-item" key={file.name} style={{cursor:"default"}}><div className="expense-item-header"><div><div className="expense-title">{file.name}</div><div className="expense-meta">{file.modifiedAtBudapest}</div></div><strong>{size(file.sizeBytes)}</strong></div></div>)}{!latestFiles.length&&<div className="muted">No automatic backup files found yet.</div>}</div></div>}</div>
      <div className="card section-card"><button className="section-head" onClick={()=>toggle("downloads")}><div><div className="section-title">Manual downloads</div><div className="section-summary">Database, JSON and raw status</div></div><span className="chevron">{open.downloads?"-":"+"}</span></button>{open.downloads&&<div className="section-body"><div className="settings-actions"><a className="btn full" href="/api/backup/db">Download DB backup</a><a className="btn secondary full" href="/api/backup/json">Download JSON export</a><a className="btn secondary full" href="/api/backup/auto-status">Raw auto status</a></div></div>}</div>
    </section>
  </main>;
}
