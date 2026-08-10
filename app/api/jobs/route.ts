type RawJob = {
  id?: string;
  title?: string;
  companyName?: string;
  employer?: { name?: string };
  listingDate?: string;
  listingDateDisplay?: string;
  salaryLabel?: string;
  teaser?: string;
  locations?: Array<{ label?: string }>;
  workTypes?: string[];
  workArrangements?: {
    displayText?: string;
    data?: Array<{ label?: { text?: string } }>;
  };
  classifications?: Array<{
    classification?: { description?: string };
    subclassification?: { description?: string };
  }>;
};

type SearchPage = {
  jobs: RawJob[];
  totalPages: number;
  totalCount: number;
};

type JobResult = {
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

const JOBSTREET_SEARCH_URL = "https://my.jobstreet.com/jobs";
const MAX_KEYWORDS = 12;
const MAX_PAGES_PER_KEYWORD = 5;

function extractReduxState(html: string) {
  const marker = "window.SEEK_REDUX_DATA";
  const markerIndex = html.indexOf(marker);
  if (markerIndex === -1) throw new Error("JobStreet did not return readable search data.");

  const start = html.indexOf("{", markerIndex + marker.length);
  if (start === -1) throw new Error("JobStreet search data was incomplete.");

  let depth = 0;
  let inString = false;
  let escaped = false;

  for (let index = start; index < html.length; index += 1) {
    const character = html[index];
    if (inString) {
      if (escaped) escaped = false;
      else if (character === "\\") escaped = true;
      else if (character === '"') inString = false;
      continue;
    }
    if (character === '"') inString = true;
    else if (character === "{") depth += 1;
    else if (character === "}") {
      depth -= 1;
      if (depth === 0) return JSON.parse(html.slice(start, index + 1));
    }
  }

  throw new Error("JobStreet search data ended unexpectedly.");
}

function malaysiaDateKey(value: string | Date) {
  const parts = new Intl.DateTimeFormat("en-GB", {
    timeZone: "Asia/Kuala_Lumpur",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).formatToParts(new Date(value));
  const get = (type: string) => parts.find((part) => part.type === type)?.value ?? "";
  return `${get("year")}-${get("month")}-${get("day")}`;
}

function normaliseText(value: string) {
  return value.toLowerCase().replace(/[^a-z0-9+#.]+/g, " ").trim();
}

function titleMatches(title: string, keywords: string[]) {
  const normalTitle = normaliseText(title);
  return keywords.some((keyword) => normalTitle.includes(normaliseText(keyword)));
}

function cleanKeywords(value: unknown) {
  if (!Array.isArray(value)) return [];
  const unique = new Map<string, string>();
  for (const item of value) {
    if (typeof item !== "string") continue;
    const keyword = item.trim().slice(0, 60);
    if (keyword) unique.set(keyword.toLowerCase(), keyword);
  }
  return [...unique.values()].slice(0, MAX_KEYWORDS);
}

async function fetchSearchPage(keyword: string, location: string, page: number): Promise<SearchPage> {
  const url = new URL(JOBSTREET_SEARCH_URL);
  url.searchParams.set("keywords", keyword);
  if (location) url.searchParams.set("where", location);
  url.searchParams.set("daterange", "1");
  url.searchParams.set("sortmode", "ListedDate");
  if (page > 1) url.searchParams.set("page", String(page));

  const response = await fetch(url, {
    headers: {
      Accept: "text/html,application/xhtml+xml",
      "Accept-Language": "en-MY,en;q=0.9",
      "User-Agent": "Mozilla/5.0 (compatible; JobScoutMY/1.0; public-job-search)",
    },
  });

  if (!response.ok) throw new Error(`JobStreet returned ${response.status}.`);
  const html = await response.text();
  const state = extractReduxState(html) as {
    results?: {
      totalPages?: number;
      totalCount?: number;
      results?: { jobs?: RawJob[] };
    };
  };

  return {
    jobs: state.results?.results?.jobs ?? [],
    totalPages: Number(state.results?.totalPages ?? 1),
    totalCount: Number(state.results?.totalCount ?? 0),
  };
}

function toJobResult(raw: RawJob, keyword: string): JobResult | null {
  if (!raw.id || !raw.title || !raw.listingDate) return null;
  return {
    id: raw.id,
    title: raw.title,
    company: raw.companyName || raw.employer?.name || "",
    location: raw.locations?.map((item) => item.label).filter(Boolean).join(" · ") || "Malaysia",
    salary: raw.salaryLabel || "",
    teaser: raw.teaser || "",
    listingDate: raw.listingDate,
    listingDateDisplay: raw.listingDateDisplay || "Today",
    workType: raw.workTypes?.join(", ") || "",
    arrangement:
      raw.workArrangements?.displayText ||
      raw.workArrangements?.data?.[0]?.label?.text ||
      "",
    classification:
      raw.classifications?.[0]?.subclassification?.description ||
      raw.classifications?.[0]?.classification?.description ||
      "",
    url: `https://my.jobstreet.com/job/${encodeURIComponent(raw.id)}`,
    matchedKeywords: [keyword],
  };
}

export async function POST(request: Request) {
  let body: Record<string, unknown>;
  try {
    body = (await request.json()) as Record<string, unknown>;
  } catch {
    return Response.json({ error: "The search request was not valid." }, { status: 400 });
  }

  const keywords = cleanKeywords(body.keywords);
  const location = typeof body.location === "string" ? body.location.trim().slice(0, 80) : "";
  const strictTitle = body.strictTitle !== false;
  const requestedCap = Number(body.resultCap);
  const resultCap = [100, 200, 300].includes(requestedCap) ? requestedCap : 100;

  if (!keywords.length) {
    return Response.json({ error: "Add at least one job title keyword." }, { status: 400 });
  }

  const jobsById = new Map<string, JobResult>();
  const totalPagesByKeyword = new Map(keywords.map((keyword) => [keyword, MAX_PAGES_PER_KEYWORD]));
  const warnings: string[] = [];
  let successfulRequests = 0;
  let failedRequests = 0;
  const today = malaysiaDateKey(new Date());

  for (let page = 1; page <= MAX_PAGES_PER_KEYWORD && jobsById.size < resultCap; page += 1) {
    const activeKeywords = keywords.filter(
      (keyword) => page <= (totalPagesByKeyword.get(keyword) ?? MAX_PAGES_PER_KEYWORD),
    );
    if (!activeKeywords.length) break;

    for (let start = 0; start < activeKeywords.length; start += 3) {
      const batch = activeKeywords.slice(start, start + 3);
      const settled = await Promise.allSettled(
        batch.map(async (keyword) => ({ keyword, page: await fetchSearchPage(keyword, location, page) })),
      );

      settled.forEach((outcome, index) => {
        const keyword = batch[index];
        if (outcome.status === "rejected") {
          failedRequests += 1;
          warnings.push(`${keyword}: ${outcome.reason instanceof Error ? outcome.reason.message : "Search failed."}`);
          totalPagesByKeyword.set(keyword, page - 1);
          return;
        }

        successfulRequests += 1;
        totalPagesByKeyword.set(
          keyword,
          Math.min(outcome.value.page.totalPages || 1, MAX_PAGES_PER_KEYWORD),
        );

        for (const rawJob of outcome.value.page.jobs) {
          if (!rawJob.listingDate || malaysiaDateKey(rawJob.listingDate) !== today) continue;
          if (strictTitle && !titleMatches(rawJob.title || "", keywords)) continue;
          const job = toJobResult(rawJob, keyword);
          if (!job) continue;
          const existing = jobsById.get(job.id);
          if (existing) {
            if (!existing.matchedKeywords.includes(keyword)) existing.matchedKeywords.push(keyword);
          } else {
            jobsById.set(job.id, job);
          }
        }
      });

      if (jobsById.size >= resultCap) break;
    }
  }

  if (!successfulRequests) {
    return Response.json(
      { error: "JobStreet did not return readable results. Please wait a moment and try again." },
      { status: 502 },
    );
  }

  const jobs = [...jobsById.values()]
    .sort((a, b) => Date.parse(b.listingDate) - Date.parse(a.listingDate))
    .slice(0, resultCap);

  return Response.json({
    jobs,
    meta: {
      generatedAt: new Date().toISOString(),
      requestedKeywords: keywords.length,
      successfulRequests,
      failedRequests,
      strictTitle,
      location,
      resultCap,
    },
    warnings: warnings.slice(0, MAX_KEYWORDS),
  });
}
