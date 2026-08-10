"use client";

import { FormEvent, useMemo, useState } from "react";

const DEFAULT_KEYWORDS = [
  "Solutions Developer",
  "Developer",
  "Mobile",
  "Mobile Developer",
  "Software",
  "Software Engineer",
  "Android",
  "Flutter",
  "Swift Developer",
];

const PAGE_SIZE = 100;

type Job = {
  id: string;
  title: string;
  company: string;
  location: string;
  salary: string;
  teaser: string;
  listingDate: string;
  listingDateDisplay: string;
  workType: string;
  arrangement: string;
  classification: string;
  url: string;
  matchedKeywords: string[];
};

type SearchResponse = {
  jobs: Job[];
  meta: {
    generatedAt: string;
    requestedKeywords: number;
    successfulRequests: number;
    failedRequests: number;
    strictTitle: boolean;
    location: string;
    resultCap: number;
  };
  warnings?: string[];
};

function escapeCsv(value: string) {
  const safeValue = /^[=+\-@]/.test(value) ? `'${value}` : value;
  return `"${safeValue.replaceAll('"', '""')}"`;
}

function downloadCsv(jobs: Job[]) {
  const headings = [
    "Job title",
    "Company",
    "Location",
    "Salary",
    "Work type",
    "Arrangement",
    "Posted",
    "Matched keyword",
    "JobStreet URL",
  ];
  const rows = jobs.map((job) =>
    [
      job.title,
      job.company,
      job.location,
      job.salary,
      job.workType,
      job.arrangement,
      job.listingDateDisplay,
      job.matchedKeywords.join(" | "),
      job.url,
    ]
      .map((value) => escapeCsv(value || ""))
      .join(","),
  );
  const csv = [headings.map(escapeCsv).join(","), ...rows].join("\r\n");
  const blob = new Blob(["\uFEFF", csv], { type: "text/csv;charset=utf-8" });
  const url = URL.createObjectURL(blob);
  const link = document.createElement("a");
  link.href = url;
  link.download = `jobstreet-developer-jobs-${new Date().toISOString().slice(0, 10)}.csv`;
  link.click();
  URL.revokeObjectURL(url);
}

export function JobScout() {
  const [keywords, setKeywords] = useState(DEFAULT_KEYWORDS);
  const [keywordDraft, setKeywordDraft] = useState("");
  const [location, setLocation] = useState("");
  const [strictTitle, setStrictTitle] = useState(true);
  const [resultCap, setResultCap] = useState(100);
  const [data, setData] = useState<SearchResponse | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");
  const [resultQuery, setResultQuery] = useState("");
  const [arrangement, setArrangement] = useState("All");
  const [page, setPage] = useState(1);

  const addKeyword = () => {
    const next = keywordDraft.trim();
    if (!next || keywords.some((keyword) => keyword.toLowerCase() === next.toLowerCase())) {
      setKeywordDraft("");
      return;
    }
    if (keywords.length < 12) setKeywords([...keywords, next]);
    setKeywordDraft("");
  };

  const filteredJobs = useMemo(() => {
    const needle = resultQuery.trim().toLowerCase();
    return (data?.jobs ?? []).filter((job) => {
      const matchesQuery =
        !needle ||
        [job.title, job.company, job.location, job.salary, job.classification]
          .join(" ")
          .toLowerCase()
          .includes(needle);
      const matchesArrangement =
        arrangement === "All" ||
        job.arrangement.toLowerCase().includes(arrangement.toLowerCase());
      return matchesQuery && matchesArrangement;
    });
  }, [arrangement, data, resultQuery]);

  const pageCount = Math.max(1, Math.ceil(filteredJobs.length / PAGE_SIZE));
  const visibleJobs = filteredJobs.slice((page - 1) * PAGE_SIZE, page * PAGE_SIZE);
  const companyCount = new Set((data?.jobs ?? []).map((job) => job.company)).size;

  async function runSearch(event: FormEvent) {
    event.preventDefault();
    if (!keywords.length) {
      setError("Add at least one job keyword before searching.");
      return;
    }

    setLoading(true);
    setError("");
    setResultQuery("");
    setArrangement("All");
    setPage(1);

    try {
      const response = await fetch("/api/jobs", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ keywords, location, strictTitle, resultCap }),
      });
      const payload = (await response.json()) as SearchResponse & { error?: string };
      if (!response.ok) throw new Error(payload.error || "JobStreet search could not be completed.");
      setData(payload);
    } catch (searchError) {
      setData(null);
      setError(
        searchError instanceof Error
          ? searchError.message
          : "Something went wrong while searching JobStreet.",
      );
    } finally {
      setLoading(false);
    }
  }

  const searchedAt = data
    ? new Intl.DateTimeFormat("en-MY", {
        timeZone: "Asia/Kuala_Lumpur",
        hour: "numeric",
        minute: "2-digit",
      }).format(new Date(data.meta.generatedAt))
    : "";

  return (
    <main>
      <header className="site-header">
        <a className="brand" href="#top" aria-label="JobScout MY home">
          <span className="brand-mark" aria-hidden="true">JS</span>
          <span>JobScout <em>MY</em></span>
        </a>
        <div className="header-status">
          <span className="live-dot" aria-hidden="true" />
          Public listings · Malaysia
        </div>
      </header>

      <section className="hero" id="top">
        <div className="hero-kicker"><span>01</span> Today’s tech roles, neatly sorted</div>
        <h1>One search.<br /><em>Fresh opportunities.</em></h1>
        <p>
          Sweep JobStreet Malaysia for developer roles listed today, remove the repeats,
          and review up to 100 jobs at a time.
        </p>
      </section>

      <section className="workspace" aria-label="Job search workspace">
        <form className="search-panel" onSubmit={runSearch}>
          <div className="panel-heading">
            <div>
              <span className="eyebrow">Search setup</span>
              <h2>What are you looking for?</h2>
            </div>
            <button
              className="text-button"
              type="button"
              onClick={() => setKeywords(DEFAULT_KEYWORDS)}
            >
              Reset list
            </button>
          </div>

          <div className="field-group">
            <label htmlFor="keyword-input">Job title keywords</label>
            <p className="field-help">Searches each term and combines matching roles.</p>
            <div className="keyword-list">
              {keywords.map((keyword) => (
                <span className="keyword-chip" key={keyword}>
                  {keyword}
                  <button
                    type="button"
                    aria-label={`Remove ${keyword}`}
                    onClick={() => setKeywords(keywords.filter((item) => item !== keyword))}
                  >
                    ×
                  </button>
                </span>
              ))}
            </div>
            <div className="add-keyword">
              <input
                id="keyword-input"
                value={keywordDraft}
                onChange={(event) => setKeywordDraft(event.target.value)}
                onKeyDown={(event) => {
                  if (event.key === "Enter") {
                    event.preventDefault();
                    addKeyword();
                  }
                }}
                placeholder="Add another title"
                maxLength={60}
              />
              <button type="button" onClick={addKeyword}>Add</button>
            </div>
            <span className="field-count">{keywords.length}/12 keywords</span>
          </div>

          <div className="field-group">
            <label htmlFor="location">Location</label>
            <div className="input-with-prefix">
              <span aria-hidden="true">MY</span>
              <input
                id="location"
                value={location}
                onChange={(event) => setLocation(event.target.value)}
                placeholder="All Malaysia"
                maxLength={80}
              />
            </div>
          </div>

          <div className="field-group">
            <span className="label-text">Result cap</span>
            <div className="segmented" aria-label="Result cap">
              {[100, 200, 300].map((cap) => (
                <button
                  key={cap}
                  type="button"
                  className={resultCap === cap ? "active" : ""}
                  aria-pressed={resultCap === cap}
                  onClick={() => setResultCap(cap)}
                >
                  {cap}
                </button>
              ))}
            </div>
            <p className="field-help">Results are displayed 100 per page.</p>
          </div>

          <label className="check-row">
            <input
              type="checkbox"
              checked={strictTitle}
              onChange={(event) => setStrictTitle(event.target.checked)}
            />
            <span className="custom-check" aria-hidden="true">✓</span>
            <span>
              <strong>Match the job title</strong>
              <small>Exclude loosely related results from JobStreet.</small>
            </span>
          </label>

          <div className="today-lock">
            <div className="calendar-tile"><b>{new Date().getDate()}</b><span>TODAY</span></div>
            <div><strong>Listed today only</strong><span>Asia/Kuala Lumpur time</span></div>
            <span className="lock-label">LOCKED</span>
          </div>

          <button className="search-button" type="submit" disabled={loading}>
            <span>{loading ? "Searching public listings…" : "Find today’s jobs"}</span>
            <span aria-hidden="true">{loading ? "•••" : "↗"}</span>
          </button>
          <p className="responsible-note">
            Uses public pages only. Search at a considerate pace and review JobStreet’s terms.
          </p>
        </form>

        <section className="results-panel" aria-live="polite" aria-busy={loading}>
          {!data && !loading && (
            <div className="empty-state">
              <div className="radar" aria-hidden="true"><i /><i /><b /></div>
              <span className="eyebrow">Ready when you are</span>
              <h2>Your shortlist starts here.</h2>
              <p>Set your keywords, then run one search to collect today’s matching developer roles.</p>
              <div className="empty-steps">
                <span><b>1</b> Search</span><i />
                <span><b>2</b> Review</span><i />
                <span><b>3</b> Export</span>
              </div>
            </div>
          )}

          {loading && (
            <div className="loading-state">
              <div className="loading-orbit" aria-hidden="true"><i /><i /></div>
              <span className="eyebrow">Searching JobStreet</span>
              <h2>Gathering today’s roles…</h2>
              <p>Checking each keyword, then removing duplicate listings.</p>
              <div className="loading-lines" aria-hidden="true"><i /><i /><i /></div>
            </div>
          )}

          {error && !loading && (
            <div className="error-state" role="alert">
              <span className="error-mark">!</span>
              <div><strong>Search paused</strong><p>{error}</p></div>
            </div>
          )}

          {data && !loading && (
            <>
              <div className="results-topbar">
                <div>
                  <span className="eyebrow">Search complete · {searchedAt}</span>
                  <h2>{data.jobs.length} fresh roles found</h2>
                  <p>
                    {data.meta.location || "Across Malaysia"} · newest first · duplicates removed
                  </p>
                </div>
                <button
                  className="export-button"
                  type="button"
                  onClick={() => downloadCsv(filteredJobs)}
                  disabled={!filteredJobs.length}
                >
                  Export CSV <span aria-hidden="true">↓</span>
                </button>
              </div>

              <div className="stats-row">
                <div><span>Roles</span><strong>{data.jobs.length}</strong></div>
                <div><span>Companies</span><strong>{companyCount}</strong></div>
                <div><span>Freshest</span><strong>{data.jobs[0]?.listingDateDisplay || "—"}</strong></div>
                <div><span>Pages checked</span><strong>{data.meta.successfulRequests}</strong></div>
              </div>

              {data.warnings && data.warnings.length > 0 && (
                <div className="warning-note">
                  Some searches could not be read, but the available results are shown.
                </div>
              )}

              <div className="result-tools">
                <div className="result-search">
                  <label htmlFor="result-filter">Filter these results</label>
                  <input
                    id="result-filter"
                    value={resultQuery}
                    onChange={(event) => { setResultQuery(event.target.value); setPage(1); }}
                    placeholder="Title, company, location…"
                  />
                </div>
                <div className="arrangement-filter">
                  <label htmlFor="arrangement">Work style</label>
                  <select
                    id="arrangement"
                    value={arrangement}
                    onChange={(event) => { setArrangement(event.target.value); setPage(1); }}
                  >
                    <option>All</option>
                    <option>Remote</option>
                    <option>Hybrid</option>
                    <option>On-site</option>
                  </select>
                </div>
                <span className="showing-count">{filteredJobs.length} shown</span>
              </div>

              {visibleJobs.length ? (
                <div className="job-list">
                  <div className="job-list-head" aria-hidden="true">
                    <span>Role &amp; company</span><span>Location</span><span>Posted</span><span />
                  </div>
                  {visibleJobs.map((job, index) => (
                    <article className="job-row" key={job.id}>
                      <span className="row-number">{String((page - 1) * PAGE_SIZE + index + 1).padStart(2, "0")}</span>
                      <div className="job-main">
                        <div className="job-tags">
                          {job.matchedKeywords.slice(0, 2).map((keyword) => <span key={keyword}>{keyword}</span>)}
                          {job.arrangement && <span className="muted-tag">{job.arrangement}</span>}
                        </div>
                        <h3><a href={job.url} target="_blank" rel="noreferrer">{job.title}</a></h3>
                        <p>{job.company || "Company not listed"}</p>
                        <small>{job.salary || "Salary not listed"} · {job.workType || "Work type not listed"}</small>
                      </div>
                      <div className="job-location"><span>Location</span>{job.location || "Malaysia"}</div>
                      <div className="job-date"><span>Posted</span><strong>{job.listingDateDisplay}</strong></div>
                      <a className="open-job" href={job.url} target="_blank" rel="noreferrer" aria-label={`Open ${job.title} on JobStreet`}>↗</a>
                    </article>
                  ))}
                </div>
              ) : (
                <div className="no-filter-results">
                  <strong>No roles match these filters.</strong>
                  <button type="button" onClick={() => { setResultQuery(""); setArrangement("All"); }}>Clear filters</button>
                </div>
              )}

              {pageCount > 1 && (
                <nav className="pagination" aria-label="Results pages">
                  <button type="button" disabled={page === 1} onClick={() => setPage(page - 1)}>← Previous</button>
                  <span>Page <b>{page}</b> of {pageCount} · 100 per page</span>
                  <button type="button" disabled={page === pageCount} onClick={() => setPage(page + 1)}>Next →</button>
                </nav>
              )}
            </>
          )}
        </section>
      </section>

      <footer>
        <span>Built for focused job hunting in Malaysia.</span>
        <span>JobScout MY is independent and not affiliated with JobStreet or SEEK.</span>
      </footer>
    </main>
  );
}
