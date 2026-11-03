"use client";

import AgentSidebar from "@/app/components/agent/AgentSidebar";

export default function AgentShell({
  children,
  activePath,
}: {
  children: React.ReactNode;
  activePath: string;
}) {
  return (
    <div className="flex min-h-screen">
      <AgentSidebar activePath={activePath} />
      <div className="min-w-0 flex-1">{children}</div>
    </div>
  );
}

