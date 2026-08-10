import type { Metadata } from "next";
import { JobScout } from "./JobScout";

export const metadata: Metadata = {
  title: "JobScout MY — Today's Developer Jobs",
  description:
    "Search today's public JobStreet Malaysia developer listings, remove duplicates, and export the results to CSV.",
};

export default function Home() {
  return <JobScout />;
}
