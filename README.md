# CangjieCommunityKnowledgeBase (CKB)

CKB 为仓颉开发工具和代码模型提供带来源的知识检索。它把文档、标准库源码和经过审核的知识条目整理为可查询的索引，通过 CLI、MCP 和 HTTP 返回 API 声明、示例与引用。默认使用本地数据，联网同步和向量后端需要单独配置。

## 当前数据与评测结果

截至 2026-12-30，最近一次正式 Student 评测完成于 2026-12-04。GLM-5.2 对 164 道 Cangjie-HumanEval 题各生成一次答案，Base 和 Plus 使用同一份答案。

| 统计口径 | 通过数 | pass@1 |
| --- | ---: | ---: |
| Base | 158 / 164 | 96.34% |
| Base 与 Plus 均通过 | 156 / 164 | 95.12% |

6 道题未通过 Base，另有 2 道通过 Base 但未通过 Plus。正式评测使用 `api-facts-reviewed-r1-20261202`，共 7,833 条记录。下表中的本地快照尚未进行新一轮正式评测。

| 本地快照（2026-12-29 验证） | 状态 |
| --- | --- |
| 版本 | `api-facts-locked-r27-20261225` |
| 知识记录 / 文本索引 | 8,039 / 8,039 |
| 符号索引 | 6,298 |
| 向量索引 | 0，向量后端处于 `degraded` 状态 |

R27 将标准库和扩展库的符号引用绑定到仓库、提交和源码路径。4,490 张可见符号卡均能定位来源，其中 271 张标记为弃用。当前版本还修复了多行示例在知识包中只保留首行的问题。2026-12-29 的业务回归通过 1,947 项测试，未跳过任何用例。

## 本地查询

运行时数据不随 Git 仓库分发。首次使用请先完成下方构建，再按[恢复知识库](docs/reproducibility/restore-knowledge-base.md)或[从源码重建](docs/reproducibility/rebuild-from-source.md)准备数据。已有本地知识库时，从仓库根目录执行以下只读检查。

```bash
store="$PWD/ckb-data"
./target/release/bin/main --store "$store" status
./target/release/bin/main --store "$store" query "ArrayList.add"
```

先核对 `activeKnowledgeVersion` 和 `indexKinds`，再检查查询返回的 `knowledgeVersion` 及来源数量。上述 R27 快照查询返回 4 条源码证据。不同版本的结果可能不同。若记录数为零，先检查 `--store` 指向的目录和快照状态。

## Layout

- `src/`: Cangjie implementation and CLI entrypoint.
- `test/`: Unit, contract and regression tests for the knowledge base.
- `integration-test/`: explicit long-running full 164-case certification tests.
- `docs/`: architecture and operating notes.
- `data/`: tracked storage layout. Local snapshots live under `ckb-data/`.
- `reproducibility/`: versioned manifests and environment constraints.
- `LICENSE`: project license.

## Build and Test

Use Cangjie SDK 1.0.0. Set `CANGJIE_SDK_ROOT` to its installation directory and `MAGIC_PATH` to the CangjieMagic checkout containing the platform-specific stdx libraries listed in `cjpm.toml`. Run each block from the repository root.

```bash
: "${CANGJIE_SDK_ROOT:?set CANGJIE_SDK_ROOT to the extracted SDK root}"
source "${CANGJIE_SDK_ROOT}/envsetup.sh"
export MAGIC_PATH="${MAGIC_PATH:?set MAGIC_PATH to the CangjieMagic root}"
cjpm clean
cjpm build -i
cjpm test -j 1

cd test
cjpm clean
cjpm build -i
cjpm test -j 1
```

The default `test` package contains unit, boundary, positive, negative, and
regression tests. It deliberately does not generate the complete 164-case
certification run.

Run the long full-164 integration gate explicitly:

```bash
cd integration-test
cjpm clean
cjpm build -i
cjpm test -j 1
```

The integration test constructs the 164-case runner proof once and reuses it
for both certified publication/tamper rejection and polluted-candidate
rejection.

## 复现 HumanEval 158/164（历史 W7 基线）

以下文档对应仓库内的 W7 portable 参考运行。该轮 strict pass@1 为 158/164，raw pass@1 为 160/164。W7 的 strict 数值恰好与 12 月正式评测的 Base 相同，两轮的知识版本和计分口径不同。复现 W7 时请使用以下冻结身份。

- knowledgeVersion：`ckb-first-init-1-0-0-candidate`
- records / vector points：7,817 / 7,817
- vector dimension：1,024
- reference：`reproducibility/manifests/reference-run.json`
- public evidence hash：`sha256:5e7fbb60be8bb6c8660a758cbf86d432103c748130fddbe29f6885e552fe4516`

复现的目的是让第三方恢复或重建同一套 portable CKB，使用自己的 Claude Code、GLM-5.2 凭据和 CKB MCP 独立测试。

- [复现文档导航](docs/reproducibility/README.md)
- [快速开始](docs/reproducibility/quick-start.md)
- [恢复知识库](docs/reproducibility/restore-knowledge-base.md)
- [从源码重建](docs/reproducibility/rebuild-from-source.md)
- [配置 Claude Code 与 GLM-5.2](docs/reproducibility/configure-claude-glm.md)
- [冻结 HumanEval+ authority delivery](docs/reproducibility/freeze-humaneval-authority-delivery.md)
- [运行 HumanEval 164](docs/reproducibility/run-humaneval-164.md)
- [严格计分](docs/reproducibility/verify-strict-pass-at-1.md)
- [结果口径](docs/reproducibility/result-interpretation.md)
- [故障处理](docs/reproducibility/troubleshooting.md)
- [发布维护手册](docs/reproducibility/release-maintainer-runbook.md)

通过标准是参考清单、知识身份、记录数、向量数和公共证据哈希均一致。每轮独立报告结果。

失败处理遵循复现文档。身份或哈希不一致时停止并核查输入，保留原始评测记录。

## CLI

```bash
cjpm run --run-args doctor
cjpm run --run-args metrics
cjpm run --run-args "query func named parameters"
cjpm run --run-args "evidence HttpClient"
cjpm run --run-args "source_analysis repo=cangjie/stdx ref=main path=src/http/client.cj query=compile_error"
cjpm run --run-args "service-once health"
cjpm run --run-args "backup target/ckb-active-copy"
```

The `doctor` command reports logical storage paths, source-scope coverage,
index counts, and scheduler state. It does not expose local mirror paths.
The `schema` command also reports the GitCode live official API, auth header
strategy, transport diagnostics, and dry-run/apply acceptance order.

`source_analysis` is an explicit on-demand capability for issue/PR debugging
and review workflows. It accepts `repo`, `ref`, `query`, `issueUrl`, `prUrl`,
`changedFiles`, `candidatePaths`, `allowCloneFallback`, `maxFiles`, `maxBytes`,
and `timeoutMillis`. The current SRC-0/SRC-1/SRC-2 implementation reads source
through API raw first and contents fallback second; it reports degraded status
instead of cloning when fallback is disabled or unavailable.

## MCP Access

CKB exposes two MCP transports for read-only Cangjie knowledge access.

`mcp-stdio` is for local MCP clients that launch CKB as a child process:

```bash
cjpm run --skip-build --run-args "--store $(pwd)/ckb-data mcp-stdio"
```

It writes only JSON-RPC responses to stdout. JSON-RPC notifications such as
`notifications/initialized` and `notifications/cancelled` produce no stdout
line.

`service-http` exposes MCP Streamable HTTP on `/mcp`:

```bash
source "${CANGJIE_SDK_ROOT:?set CANGJIE_SDK_ROOT}/envsetup.sh"
export OPENSSL_ROOT="${OPENSSL_ROOT:-$(brew --prefix openssl@3)}"
export DYLD_LIBRARY_PATH="${OPENSSL_ROOT}/lib:$DYLD_LIBRARY_PATH"
export cjHeapSize=4GB
cjpm run --skip-build --run-args "--store $(pwd)/ckb-data service-http"
```

The 4GB heap is the production service safety gate for production-scale
snapshots, not a measured minimum for every knowledge base. Service-style
commands fail before loading the snapshot when `cjHeapSize` is missing,
invalid, or below 4096MiB. See
[Service HTTP operations](docs/service-http-operations.md) for health checks,
error codes, port diagnostics, and binary launch examples.

The first-stage Streamable HTTP contract is:

- `POST /mcp` accepts one JSON-RPC object with
  `Accept: application/json, text/event-stream` and
  `Content-Type: application/json`.
- `initialize` must request `protocolVersion=2025-06-18`; CKB returns
  `Mcp-Session-Id`.
- Follow-up POST/GET/DELETE requests must carry `Mcp-Session-Id` and
  `MCP-Protocol-Version: 2025-06-18`.
- JSON-RPC requests return `200 application/json`.
- JSON-RPC notifications/responses return `202` with an empty body.
- `GET /mcp` returns `text/event-stream` and starts with
  `: ckb-mcp-ready`.

MCP exposes only the Cangjie read-only tools/resources/prompts. It does not
expose admin refresh, update, repository sync, event ingest, or code execution
tools.

## Local Knowledge Store

CKB stores knowledge on the local filesystem. For this workspace, the formal
persistent store is:

```text
<CKB_PROJECT_ROOT>/ckb-data
```

Use this same `--store` path for `sync-live`, `rebuild-index`, `query`,
`evidence`, `source_analysis`, `service`, `backup`, and `restore`:

```bash
export CKB_PROJECT_ROOT="$(pwd)"
cjpm run --skip-build --run-args "--config ckb-live.conf --store ${CKB_PROJECT_ROOT}/ckb-data sync-live --apply --max-repos 5 --max-files-per-repo 2 --max-items 30"
cjpm run --skip-build --run-args "--config ckb-live.conf --store ${CKB_PROJECT_ROOT}/ckb-data rebuild-index"
cjpm run --skip-build --run-args "--config ckb-live.conf --store ${CKB_PROJECT_ROOT}/ckb-data evidence README"
```

Do not use `target/ckb-data` as a formal persistent knowledge store.
`target/` is a build artifact directory, and `cjpm clean` removes it. The
project `data/` directory is only the committed logical layout skeleton; live
knowledge records belong under the configured `--store`.

The physical store layout is:

```text
raw/
normalized/
metadata/
index/
derived/
cache/
```

Doctor and status output intentionally show logical `data/...` paths instead
of absolute local host paths.

## GitCode Live Sync Scope

CKB GitCode live sync supports public repositories only. Public repository
enumeration and public source reads are the only repository acquisition path in
this implementation. Repositories whose visibility is private, internal, or
unknown are out of scope and must not enter knowledge acquisition, indexing, or
trusted evidence.

Do not add or document any repository-visibility setting that expands live sync
beyond public repositories, or any alternate bypass for private/internal
repository acquisition. Historical notes about future private-repository
support are analysis only and are not part of the implemented live sync
contract.

For live GitCode acceptance of public repositories, create only ignored local
files:

```text
network.enabled=true
gitcode.baseUrl=https://api.gitcode.com/api/v5
gitcode.authMode=token
gitcode.authHeader=private-token
gitcode.tokenFile=tokenFile
website.enabled=true
docs.enabled=true
network.timeoutMillis=10000
network.retryCount=2
network.proxy=
network.envProxyEnabled=false
network.noProxy=
network.insecureSkipTlsVerify=false
network.caFile=
```

`tokenFile` must contain exactly one GitCode PAT line. Do not include `token=`,
`Bearer`, `PRIVATE-TOKEN`, quotes, comments, or any other prefix. Run schema and
doctor/status first, then anonymous dry-run, credentialed dry-run only if
needed, limited apply, rebuild-index, and final status/evidence checks. Never
commit `ckb-live.conf`, `tokenFile`, or terminal output containing credentials.

Live HTTP sync uses the native Cangjie HTTP/TLS transport by default. `network.proxy`
accepts an HTTP proxy such as `http://127.0.0.1:7897`; HTTPS targets use an HTTP
CONNECT tunnel through that proxy. `network.envProxyEnabled=true` allows the
transport to honor process proxy environment variables, while `network.noProxy`
lists comma-separated hosts or suffixes that must bypass proxy routing.
`network.insecureSkipTlsVerify` defaults to `false` and should stay disabled for
production acceptance unless a controlled diagnostic explicitly requires it.
`network.caFile` is optional and maps a user-provided CA bundle to
`SSL_CERT_FILE` for the native TLS child process. Leave it empty to use the
platform default, or set it explicitly to the CA bundle selected for the
deployment. Human-facing doctor and dry-run output redacts tokens, cookies,
proxy passwords, and local absolute paths.
GitCode source file fetches use the official source API in priority order:
raw file (`/repos/:owner/:repo/raw/:path?ref=:ref`) first, then
contents/base64 (`/repos/:owner/:repo/contents/:path?ref=:ref`) as the
fallback contract, then degraded reporting. Raw responses are accepted only
for text/Markdown or UTF-8 octet-stream bodies within the source file byte
limit reported by dry-run output.

On macOS, native network commands bootstrap their own TLS runtime before the
request path runs. The bootstrap follows the Metis Gateway launch pattern by
restarting the command with OpenSSL 3 and Cangjie/stdx dynamic library paths in
`DYLD_LIBRARY_PATH`. It does not generate CA bundles or repair certificate trust
stores. When `network.caFile` is configured, the bootstrap passes that explicit
file to OpenSSL through `SSL_CERT_FILE`.

For TLS or route diagnostics, use the read-only native HTTP smoke command
before running live sync:

```bash
cjpm run --skip-build --run-args "native-http-smoke https://api.gitcode.com/api/v5/orgs/cangjie/repos?type=public&page=1&per_page=1"
```

The smoke command does not resolve GitCode credentials, does not read
`tokenFile` or cookie files, and does not write raw, candidate, or active
knowledge data. It only performs a native GET for an allowlist URL and reports
route mode, target host, TLS verify mode, HTTP status, transport class, and a
redacted diagnostic.

TLS failures are diagnosed by the native transport. DNS failures such as
`Failed to resolve address` are reported as `dns`; certificate trust failures
such as `unknown CA` or `certificate verify failed` are reported as
`tls_unknown_ca`; hostname and expired-certificate failures have separate TLS
diagnostic classes. Missing OpenSSL runtime functions are reported as
`tls_runtime`. A `tls_unknown_ca` result is diagnostic only; CKB does not
automatically repair the host CA trust configuration. Do not promote
`network.insecureSkipTlsVerify=true` as an operating solution.

## Production Embedding and Vector DB

The default runtime remains deterministic embedding plus the local-file vector
store. Production semantic retrieval is configured explicitly with Ollama
`bge-m3:latest` and Qdrant:

```text
embedding.provider=ollama
embedding.model=bge-m3:latest
embedding.endpoint=http://127.0.0.1:11434/api/embed
embedding.dimensions=1024
embedding.batchSize=16
embedding.timeoutMillis=30000
embedding.retryCount=2
embedding.allowPrivateEndpoint=true

vector.backend=qdrant
vector.endpoint=http://127.0.0.1:6333
vector.activeCollection=ckb_active
vector.candidateCollection=ckb_candidate
vector.dimensions=1024
vector.distance=Cosine
vector.timeoutMillis=10000
vector.retryCount=2
vector.apiKeyFile=
vector.allowPrivateEndpoint=true
```

`embedding.allowPrivateEndpoint` and `vector.allowPrivateEndpoint` are scoped to
the embedding/vector adapters. They do not widen GitCode or website source
fetch private-network access. Runtime summaries report endpoint and api-key
presence only; token contents and local paths must stay redacted.

The runtime factory now has explicit `embedding.provider=ollama` and
`vector.backend=qdrant` branches backed by `OllamaEmbeddingProvider` and
`QdrantVectorStore`. Production configs must use these adapters directly rather
than silently falling back to deterministic/local behavior.

Generated CKB data, Qdrant storage, `ckb-live.conf`, token files, and local
acceptance logs must remain ignored local files. Do not bypass `.gitignore` or
commit anything under local `ckb-data/` directories.

Detailed production semantic retrieval runbook:
`docs/production-embedding-vector-db.md`.

## Service Protocol

CKB can run as a long-lived stdio service:

```bash
cjpm run --run-args "--config ckb-live.conf --store ${CKB_PROJECT_ROOT}/ckb-data service"
```

The service prints one key-value response per command. Supported commands are:
`health`, `status`, `metrics`, `query <text>`, `evidence <text>`,
`source_analysis repo=<owner/repo> ref=<ref> path=<path> query=<text>`, `sync`,
`rebuild`, `scheduler-run`, `backup <path>`, `restore <path>`, `restart`, and
`stop`. `stop` performs a graceful exit. `restart` reloads the active snapshot
from the configured `--store`. No user home files are read unless an explicit
`--config` path names them; token values and absolute local paths are redacted
from human-facing output.

## API Surface

The core MCP-like functions are available from `src/core.cj`:

- `cangjie_source_search`
- `cangjie_doc_search`
- `cangjie_website_search`
- `cangjie_web_candidate_search`
- `cangjie_hybrid_search`
- `cangjie_evidence_pack`
- `cangjie_source_analysis`
- `cangjie_knowledge_status`

Web candidate evidence is always marked `requiresReview=true` by default.

Source analysis is disabled by default. When `sourceAnalysis.enabled=true`, CKB
may shallow-clone public GitCode repositories into
`${TMPDIR:-/tmp}/ckb-source-analysis` or an absolute configured
`sourceAnalysis.workspaceRoot`, select only requested source/text files, return
repository-relative citations and body hashes, and clean temporary run
directories by default. Private, internal, unknown visibility, non-GitCode clone
hosts, binary files, build outputs, and absolute checkout paths are excluded.

Operational integration with Metis and GitCodeMonitor is documented in
`docs/metis-gitcodemonitor-integration.md`. Manual production acceptance is
tracked with `docs/manual-acceptance-checklist.md`.

## Contribution Rules

Keep knowledge synchronization, storage, indexing, and evidence-pack lifecycle
inside this project. Do not generate final GitCode replies here; Metis owns
reply generation. Do not scan GitCode monitor cursors or write GitCode comments
here; GitCodeMonitor owns that lifecycle.
