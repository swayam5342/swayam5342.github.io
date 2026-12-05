<div align="center">

<img src="docs/icon.svg" width="88" height="88" alt="swayam5342.github.io">

# swayam5342.github.io

**Every project page, listed in one place.**

`swayam5342.github.io` is the GitHub Pages user site behind **[github.swayam.li](https://github.swayam.li/)**. It is a single static **terminal-style page** listing every repo of mine that has Pages turned on, and a **weekly GitHub Action** keeps that list, the **sitemap** and **`llms.txt`** up to date on its own.

[![GitHub Pages](https://img.shields.io/badge/hosted%20on-GitHub%20Pages-4cb3f0?style=flat-square&logo=github&logoColor=white&labelColor=0d3a55)](https://github.swayam.li/)
[![Bash](https://img.shields.io/badge/script-Bash-4cb3f0?style=flat-square&logo=gnubash&logoColor=white&labelColor=0d3a55)](scripts/update-pages-index.sh)
[![Actions](https://img.shields.io/badge/updates-weekly-4cb3f0?style=flat-square&logo=githubactions&logoColor=white&labelColor=0d3a55)](.github/workflows/update-pages-index.yml)
[![No build](https://img.shields.io/badge/build%20step-none-4cb3f0?style=flat-square&logo=html5&logoColor=white&labelColor=0d3a55)](#files)

[**Website**](https://github.swayam.li/) &nbsp;&middot;&nbsp; [How It Works](#how-it-works) &nbsp;&middot;&nbsp; [Adding a Project](#adding-a-project) &nbsp;&middot;&nbsp; [Portfolio](https://www.swayam.li)

</div>

<br>

## Table of Contents

| | |
| :--- | :--- |
| **Overview** | [How It Works](#how-it-works) &middot; [Files](#files) |
| **Use** | [Adding a Project](#adding-a-project) &middot; [Running the Update](#running-the-update) |
| **Reference** | [Verification & Testing](#verification--testing) |

<br>

## How It Works

The workflow runs every Monday at 03:17 UTC, and on demand from the Actions tab.

| | Step | What happens |
| :---: | :--- | :--- |
| 1 | **List repos** | `gh api users/swayam5342/repos` returns every repo with `has_pages` set, except this one and `websitev2`. |
| 2 | **Check each site** | `curl` follows `https://swayam5342.github.io/<repo>/` to its final URL. Anything that does not answer `200` is skipped. |
| 3 | **Rewrite the list** | The rows between `projects:start` and `projects:end` in `index.html` are replaced. Names show `-` and `_` as spaces; the repo description is the text. |
| 4 | **Rewrite the sitemap** | Pages under `github.swayam.li` go into `sitemap.xml`. A project with its own valid sitemap is linked instead, which turns `sitemap.xml` into an index and moves the URLs to `sitemap-pages.xml`. Projects on their own domain are left out. |
| 5 | **Rewrite `llms.txt`** | The same list, in the [llmstxt.org](https://llmstxt.org) format. |
| 6 | **Commit** | `github-actions[bot]` commits and pushes to `main`, only if something changed. |

> [!NOTE]
> If the GitHub API call fails or returns no projects, the script exits without writing anything, so an outage can't wipe the list.

<br>

## Files

| File | What it is | Edited by |
| :--- | :--- | :--- |
| `index.html` | The homepage. Tokyo Night colours, JetBrains Mono, light mode via `prefers-color-scheme`. | You, except the Projects rows |
| `404.html` | Shown by Pages for any missing path. Prints the path as a failed `cd`. | You |
| `sitemap.xml` | Sitemap for search engines. | The script |
| `llms.txt` | Project index for AI assistants. | The script |
| `robots.txt` | Allows everything and points to the sitemap and `llms.txt`. | You |
| `CNAME` | Custom domain, `github.swayam.li`. | You |
| `scripts/update-pages-index.sh` | The generator described above. | You |
| `.github/workflows/update-pages-index.yml` | Runs the script weekly and commits the result. | You |

> [!WARNING]
> Don't hand-edit the rows between `projects:start` and `projects:end` in `index.html`, or `sitemap.xml` and `llms.txt`. The next run overwrites them. Change the repo on GitHub instead.

<br>

## Adding a Project

| | Step | Where |
| :---: | :--- | :--- |
| 1 | Turn on GitHub Pages for the repo. | Repo **Settings → Pages** |
| 2 | Give the repo a description. It becomes the text next to the name. | Repo **About** (gear icon) |
| 3 | Run the workflow, or wait for Monday. | **Actions → Update Pages index → Run workflow** |

<details>
<summary><b>Set a description from the terminal</b></summary>

```bash
gh repo edit swayam5342/<repo> --description "What it does, in one sentence."
```

</details>

<br>

## Running the Update

**1. Requirements**

| Requirement | When |
| :--- | :--- |
| **Bash, curl** | Always. |
| **GitHub CLI (`gh`)**, logged in | Locally. In Actions, `GH_TOKEN` is set from the workflow token. |

**2. Run it from the repo root**

```bash
bash scripts/update-pages-index.sh
# sitemap: 10 urls, 0 project sitemaps; projects listed: 11
```

**3. Trigger the hosted run instead**

```bash
gh workflow run update-pages-index.yml
```

> [!TIP]
> On Windows, curl's certificate revocation check fails on some networks. The script detects Schannel and adds `--ssl-no-revoke` on its own.

<br>

## Verification & Testing

There is no build or test suite. To check a change:

```bash
bash scripts/update-pages-index.sh
git diff
```

The diff should only touch the Projects rows, `sitemap.xml` and `llms.txt`. To preview the site, open `index.html` in a browser.
