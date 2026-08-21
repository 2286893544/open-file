import { useMemo, useState } from "react";
import { ArrowDown, ArrowRight, Command, FolderOpen, MagnifyingGlass, X } from "@phosphor-icons/react";

const projects = [
  { name: "openfile", path: "~/Developer/openfile", kind: "项目" },
  { name: "api-server", path: "~/Developer/openfile/api-server", kind: "项目" },
  { name: "docs", path: "~/Developer/openfile/docs", kind: "文件夹" },
  { name: "package.json", path: "~/Developer/openfile/package.json", kind: "文件" },
  { name: "README.md", path: "~/Developer/openfile/README.md", kind: "文件" },
];
const backdropDirectories = ["~/Developer", "Applications", "Design System", "Web App", "api-server", "mobile-app", "docs", "scripts"];

export function App() {
  const [query, setQuery] = useState("");
  const [selectedProject, setSelectedProject] = useState(projects[0].name);
  const [downloaded, setDownloaded] = useState(false);
  const [mobileOpen, setMobileOpen] = useState(false);
  const visibleProjects = useMemo(() => {
    const normalized = query.trim().toLowerCase();
    if (!normalized) return projects;
    return projects.filter((project) => `${project.name} ${project.path} ${project.kind}`.toLowerCase().includes(normalized));
  }, [query]);
  const handleDownload = () => {
    setDownloaded(true);
    window.setTimeout(() => setDownloaded(false), 3600);
  };

  return (
    <main className="site-shell">
      <div className="responsive-site">
      <nav className="topbar" aria-label="主导航">
        <a className="brand" href="#top" aria-label="Open File 首页"><img src="/assets/open-file-app-icon.png" alt="Open File 图标" /><span>Open File</span></a>
        <div className="nav-links"><a href="#features">特性</a><a href="#workflow">快捷键</a><a href="#privacy">隐私</a></div>
        <button className="download-button compact" onClick={handleDownload}><ArrowDown size={18} weight="bold" />下载 Open File</button>
        <button className="menu-button" aria-label="打开导航" onClick={() => setMobileOpen(!mobileOpen)}><span /><span /></button>
      </nav>
      {mobileOpen && <div className="mobile-menu"><a href="#features" onClick={() => setMobileOpen(false)}>特性</a><a href="#workflow" onClick={() => setMobileOpen(false)}>快捷键</a><a href="#privacy" onClick={() => setMobileOpen(false)}>隐私</a><button className="download-button" onClick={handleDownload}>下载 Open File</button></div>}

      <section className="hero" id="top">
        <div className="directory-backdrop" aria-hidden="true">
          {backdropDirectories.map((directory) => <div key={directory}><FolderOpen size={22} weight="fill" /><span>{directory}</span></div>)}
        </div>
        <div className="hero-copy">
          <div className="eyebrow"><span />为开发者而生</div>
          <h1>键入，即达。<br /><em>直通你的本地项目</em></h1>
          <p>Open File 是一款原生 macOS 项目启动器。用快捷键找到项目，选择编辑器，一键回到工作流。</p>
          <div className="hero-actions"><button className="download-button" onClick={handleDownload}><ArrowDown size={20} weight="bold" />下载 Open File</button><span>macOS 13+ · Intel & Apple Silicon</span></div>
        </div>
        <div className="hero-mark" aria-hidden="true"><img src="/assets/open-file-app-icon.png" alt="" /></div>
        <div className="palette-stage" aria-label="Open File 项目搜索演示">
          <div className="palette-topline"><div className="palette-title"><FolderOpen size={20} weight="duotone" />打开项目</div><span><Command size={13} />K</span></div>
          <label className="search-input"><MagnifyingGlass size={22} /><input value={query} onChange={(event) => setQuery(event.target.value)} placeholder="搜索项目或路径…" aria-label="搜索项目" />{query && <button onClick={() => setQuery("")} aria-label="清空搜索"><X size={16} /></button>}</label>
          <div className="project-list">{visibleProjects.length ? visibleProjects.map((project) => <button key={project.name} className={`project-row ${selectedProject === project.name ? "active" : ""}`} onClick={() => setSelectedProject(project.name)}><div className="folder-tile"><FolderOpen size={20} weight="fill" /></div><span className="project-meta"><strong>{project.name}</strong><small>{project.path}</small></span><span className="project-kind">{project.kind}</span>{selectedProject === project.name && <ArrowRight className="row-arrow" size={18} weight="bold" />}</button>) : <p className="empty-state">没有找到匹配项目</p>}</div>
          <div className="palette-footer"><span>↑↓ 选择</span><span>↵ 打开</span><span>⌘O 在 Finder 中显示</span><span>⌘P 切换项目</span></div>
        </div>
      </section>

      <section className="flow-section" id="workflow">
        <p className="section-kicker">三击之间，回到你的心流</p>
        <div className="flow-steps">
          <article><span className="step-number">1</span><div className="key-pair"><kbd>⌘</kbd><kbd>K</kbd></div><h2>快捷键呼出</h2><p>一键呼出，随手即达。</p></article>
          <ArrowRight className="flow-arrow" size={38} weight="thin" />
          <article><span className="step-number">2</span><div className="mini-search"><MagnifyingGlass size={21} /><span>{query || "输入即匹配"}</span></div><h2>输入即匹配</h2><p>名称、路径、类型与分支，都在本地快速筛选。</p></article>
          <ArrowRight className="flow-arrow" size={38} weight="thin" />
          <article><span className="step-number">3</span><div className="mini-open"><FolderOpen size={28} weight="fill" /><span>Trae CN</span><ArrowRight size={21} /></div><h2>在熟悉的工具中打开</h2><p>Trae CN、Cursor、VS Code，项目从此不必绕路。</p></article>
        </div>
      </section>
      <section className="feature-story" id="features"><div className="feature-icon"><Command size={42} weight="light" /></div><div><p className="section-kicker">少一次寻找，多一段专注</p><h2>让路径归位，<br />把时间还给开发。</h2></div><p className="feature-description">本地索引、编辑器选择和项目工作流都留在你的 Mac 上。Open File 只做一件事：让下一步来得更快。</p></section>
      <footer id="privacy"><a className="brand" href="#top"><img src="/assets/open-file-app-icon.png" alt="Open File 图标" /><span>Open File</span></a><p>专为开发者设计 · 完全本地</p></footer>
      </div>
      {downloaded && <div className="download-notice" role="status"><span className="notice-dot" />下载将随正式版本开放</div>}
    </main>
  );
}
