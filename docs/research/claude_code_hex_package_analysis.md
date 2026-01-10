# Comprehensive Analysis: claude_code Hex Package

**Date:** January 9, 2026
**Package:** `claude_code` (https://github.com/guess/claude_code)
**Version Analyzed:** 0.13.2
**License:** MIT

---

## Executive Summary

The `claude_code` hex package is an Elixir SDK that provides a native interface to the Claude Code CLI. Rather than making direct API calls to Anthropic, it spawns the `claude` command as a subprocess and communicates via bidirectional streaming JSON. The SDK enables Elixir developers to build AI agents and applications that interact with Claude in a production-ready, fault-tolerant manner using OTP primitives (GenServers, Supervisors, Streams).

**Key Characteristics:**
- Does NOT make direct API calls; delegates all API communication to the Claude CLI
- Uses persistent CLI subprocesses for efficient multi-turn conversations
- Built on native Elixir Streams for real-time response handling
- Emphasizes OTP supervision patterns for production reliability
- ~9,249 lines of code across 31 modules

---

## Table of Contents

1. [Core Functionality](#core-functionality)
2. [Architecture](#architecture)
3. [Usage & Integration](#usage--integration)
4. [Extensibility](#extensibility)
5. [Comparison & Context](#comparison--context)
6. [Limitations & Maintenance](#limitations--maintenance)
7. [Key Questions Answered](#key-questions-answered)

---

## Core Functionality

### What It Does (Brief Summary)

The `claude_code` hex package is an Elixir SDK that provides a native interface to the Claude Code CLI. It spawns the `claude` command as a subprocess and communicates via bidirectional streaming JSON. The SDK enables Elixir developers to build AI agents and applications that interact with Claude in a production-ready, fault-tolerant manner using OTP primitives (GenServers, Supervisors, Streams).

**Distinctive Features:**
- Does NOT make direct API calls; delegates all API communication to the Claude CLI
- Uses persistent CLI subprocesses for efficient multi-turn conversations
- Built on native Elixir Streams for real-time response handling
- Emphasizes OTP supervision patterns for production reliability

### Key Abstractions and Modules

**Core API Modules:**
- `ClaudeCode` - Main module providing `start_link/1`, `stream/3`, `query/2`, `stop/1`, `get_session_id/1`, `clear/1`
- `ClaudeCode.Session` - GenServer that manages CLI subprocess lifecycle, request queueing, and subscriber management
- `ClaudeCode.Stream` - Stream utilities with 12+ helper functions for filtering, transforming, and processing message streams
- `ClaudeCode.Supervisor` - OTP Supervisor for managing multiple named Claude sessions with fault tolerance

**Message System:**
- `ClaudeCode.Message` - Unified message parsing supporting: SystemMessage, AssistantMessage, UserMessage, ResultMessage, PartialAssistantMessage (streaming events)
- `ClaudeCode.Content` - Content block parsing: TextBlock, ThinkingBlock, ToolUseBlock, ToolResultBlock

**Configuration & Options:**
- `ClaudeCode.Options` - NimbleOptions-based validation for 30+ session and query options
- `ClaudeCode.CLI` - Binary detection and command argument building
- `ClaudeCode.Input` - JSON input formatting

**Adapters & Communication:**
- `ClaudeCode.Adapter` - Behaviour defining adapter interface
- `ClaudeCode.Adapter.CLI` - Default adapter managing Port subprocess
- `ClaudeCode.Adapter.Test` - Test adapter for mocking (implements behaviour)

**Callbacks & Monitoring:**
- `ClaudeCode.ToolCallback` - Correlates tool use requests with results, invokes callbacks asynchronously
- `ClaudeCode.Types` - Type definitions matching official Claude SDK schema

**Testing:**
- `ClaudeCode.Test` - Req.Test-style test helpers with process-based isolation using NimbleOwnership
- `ClaudeCode.Test.Factory` - Data generation for messages and content blocks

**MCP Integration (Optional):**
- `ClaudeCode.MCP` - Optional Hermes MCP integration
- `ClaudeCode.MCP.Server` - Start and manage MCP servers
- `ClaudeCode.MCP.Config` - Generate MCP configuration files

**Codebase Metrics:**
- ~9,249 total lines of Elixir code
- 31 core modules across lib/
- Comprehensive test suite with 28+ test files

### How Streaming Responses Work

Streaming is built on Elixir's native `Stream` abstraction:

1. **Lazy Initialization**: `ClaudeCode.Stream.create/3` returns a Stream that only initializes on first message request
2. **Pull-Based Architecture**: Messages are pulled via `GenServer.call({:receive_next, request_ref}, timeout)`
3. **Message Flow**:
   - CLI sends line-delimited JSON via Port
   - Adapter parses JSON and sends `{:adapter_message, request_id, message}` to Session
   - Stream subscribes to messages or pulls from Session's buffer
   - Stream terminates when receiving ResultMessage or error

4. **Partial Message Support**: With `include_partial_messages: true`, enables character-level streaming via `PartialAssistantMessage` events with deltas
5. **Stream Helpers** (12 total):
   - `text_content/1`, `thinking_content/1` - Extract specific content types
   - `text_deltas/1`, `thinking_deltas/1`, `content_deltas/1` - For partial messages
   - `tool_uses/1`, `tool_results_by_name/2` - Tool-related filtering
   - `final_text/1`, `collect/1` - Common consumption patterns
   - `tap/2`, `on_tool_use/2` - Side-effect functions
   - `until_result/1`, `filter_type/1` - Flow control

**Error Handling in Streams:**
- Errors are thrown and can be caught: `{:stream_timeout, ref}`, `{:stream_init_error, reason}`, `{:stream_error, reason}`
- Manual try/catch needed around `Enum.to_list` or stream consumption

### Session Management and Supervision Strategies

**Session Lifecycle:**
1. `ClaudeCode.start_link(opts)` creates GenServer with lazy adapter initialization
2. First query calls `ensure_adapter/1` to start CLI subprocess via Port
3. Persistent connection reused for subsequent queries (no restart between turns)
4. `ClaudeCode.stop(session)` terminates session and closes Port

**Session Features:**
- **Conversation Continuity**: Automatic session ID extraction and tracking
- **Resume Support**: `ClaudeCode.start_link(resume: session_id)` continues previous conversation
- **Fork Support**: `fork_session: true` creates new session ID from existing conversation branch
- **Request Queueing**: Sequential query execution with FIFO `:queue` (CLI is single-threaded)
- **Subscriber Management**: Multiple simultaneous callers wait for their own messages

**Supervision Strategy - OTP Integration:**

```elixir
# Production pattern using ClaudeCode.Supervisor
children = [
  {ClaudeCode.Supervisor, [
    [name: :code_reviewer, system_prompt: "Review code"],
    [name: :test_writer, system_prompt: "Write tests"]
  ]}
]

Supervisor.start_link(children, strategy: :one_for_one)
```

**Benefits of Supervision:**
- Sessions automatically restart on crashes (`:permanent` restart policy)
- Fault isolation (one crash doesn't affect others)
- Zero downtime hot code reloading
- Global access from anywhere in the app via named references
- Support for distributed names: `:global`, `:via`, tuple formats

**Supervisor API:**
- `start_link/2` - Start with initial sessions
- `start_session/3` - Dynamically add sessions at runtime
- `terminate_session/2` - Remove sessions
- `list_sessions/1`, `count_sessions/1`, `restart_session/2` - Introspection

**Request Handling:**
- Internal request tracking with unique refs per query
- Timeout monitoring (default 300 seconds) with `:request_timeout` messages
- Subscriber pattern: requests track waiting GenServer clients

### Tool/MCP Support

**Tool Integration Modes:**

1. **Built-in Tools**: Control via options:
   - `:allowed_tools` - Whitelist tools: `["View", "Edit", "Bash(git:*)"]`
   - `:disallowed_tools` - Blacklist tools
   - `:tools` - Select from tool sets: `:default`, `[]`, or list
   - `:add_dir` - Additional directory access: `["/tmp", "/var/log"]`

2. **Tool Execution Tracking** (ToolCallback):
   - Correlates tool uses (from AssistantMessage) with results (from UserMessage)
   - Callback receives event map: `{name, input, result, is_error, tool_use_id, timestamp}`
   - Callbacks invoked asynchronously via Task to avoid blocking
   - Prevents memory leaks by cleaning up pending tools

3. **MCP (Model Context Protocol)** - Optional integration:
   - Requires `hermes_mcp` optional dependency (~> 0.14)
   - Allows exposing Elixir functions as tools to Claude
   - Two configuration methods:
     - `:mcp_config` - Path to MCP servers JSON config file
     - `:mcp_servers` - Map of server configs (module atoms, module maps with env, or command configs)
   - Hermes provides HTTP/SSE or stdio transport
   - Architecture: ClaudeCode → Claude CLI → Hermes MCP Server

4. **Permission Modes**:
   - `:default`, `:accept_edits`, `:bypass_permissions`, `:plan`
   - `:permission_prompt_tool` - Specify MCP tool for permission handling

---

## Architecture

### Overall Design Patterns

**1. GenServer-Based Session Management:**
- Each session is a GenServer holding state: options, adapter, requests map, query queue, session ID
- Lazy adapter initialization (connects on first query)
- Adapter message handling via `handle_info` callbacks
- Clean termination with adapter cleanup

**2. Adapter Pattern:**
- Behaviour defining `start_link/2`, `send_query/5`, `stop/1`
- Two implementations:
  - `CLI Adapter`: Port-based subprocess management
  - `Test Adapter`: Mock message delivery for testing
- Extensible for custom adapters

**3. Stream-Based Message Processing:**
- `Stream.resource/3` pattern for lazy, composable message processing
- No immediate API calls; streams compose with Enum functions
- Deferred error handling (errors thrown during stream consumption)

**4. Request/Subscriber Pattern:**
- Request tracking: unique ref, subscriber list, message buffer, status
- Pull-based: subscribers wait via `GenServer.call({:receive_next, ref})`
- Message dispatch: if subscribers exist, reply immediately; otherwise buffer
- Cleanup: cast `{:stream_cleanup, ref}` when stream completes

**5. Option Precedence System:**
Query > Session > App Config > Environment Variables > Defaults

### Use of Elixir/OTP Features

**GenServers:**
- `ClaudeCode.Session` - Main request handling and state management
- `ClaudeCode.Adapter.CLI` - Port subprocess lifecycle
- `ClaudeCode.Adapter.Test` - Test message delivery
- Linked processes for automatic cleanup on failure

**Supervisors:**
- `ClaudeCode.Supervisor` - Dynamic supervision of named sessions
- Standard `:one_for_one` strategy
- Configurable restart limits (default 3 restarts in 5 seconds)

**Streams:**
- `Stream.resource/3` for lazy message iteration
- `Stream.transform/3` for stateful operations (tool result pairing)
- Composition with `Stream.filter`, `Stream.map`, `Stream.flat_map`
- No intermediate list materialization

**Ports:**
- `/bin/sh -c` wrapper around `claude` command
- Bidirectional: Port.command/2 for input, `{port, {:data, data}}` for output
- Handles exit codes and port closure

**Processes & Links:**
- Process linking between Session and Adapter for lifecycle management
- Process.send_after/3 for timeout scheduling
- Process.whereis/1 for named process lookup
- Caller chain tracking via `Process.get("$callers")` for test isolation

**Pattern Matching & Guards:**
- Extensive use for message routing and content extraction
- Pattern matching in stream transforms

### HTTP Client Implementation

The SDK does NOT implement HTTP directly. Instead:
- All API communication delegated to Claude CLI
- CLI handles authentication via `ANTHROPIC_API_KEY` env var or `/login`
- CLI uses HTTP to access Anthropic API
- SDK communicates with CLI via Port (stdin/stdout)

**CLI Subprocess Details:**
- Command: `claude --input-format stream-json --output-format stream-json --verbose`
- Working directory: configurable via `:cwd` option
- Input format: line-delimited JSON messages
- Output format: line-delimited JSON responses

### Configuration System

**NimbleOptions-Based Validation:**

Configuration handled in `ClaudeCode.Options` module with two schemas:
1. **Session Schema** (used in `start_link/1`):
   - 30+ options grouped by category
   - Validated at session creation
   - Some merge with app config defaults

2. **Query Schema** (used in `stream/3`):
   - Subset of options (can't override `:api_key`, `:name`, `:timeout`)
   - Override session defaults per query
   - Validated before execution

**Key Configuration Options:**

| Category | Options |
|----------|---------|
| **Authentication** | `:api_key` (env fallback: `ANTHROPIC_API_KEY`) |
| **Claude Config** | `:model`, `:fallback_model`, `:system_prompt`, `:append_system_prompt`, `:max_turns`, `:max_budget_usd` |
| **Tool Control** | `:allowed_tools`, `:disallowed_tools`, `:add_dir`, `:tools` |
| **Agents** | `:agent` (select agent), `:agents` (define custom agents), `:betas` |
| **MCP** | `:mcp_config`, `:mcp_servers`, `:strict_mcp_config`, `:permission_mode`, `:permission_prompt_tool` |
| **Advanced** | `:json_schema`, `:settings`, `:setting_sources` |
| **Elixir-Specific** | `:name`, `:timeout` (300s default), `:resume`, `:fork_session`, `:tool_callback`, `:cwd` |

**Configuration Precedence:**
1. Query-level options (highest)
2. Session-level options
3. Application config (set in `config.exs`: `config :claude_code, api_key: "..."`)
4. Environment variables
5. Defaults (lowest)

---

## Usage & Integration

### Main Use Cases

1. **Simple Queries** - One-off questions:
   ```elixir
   {:ok, result} = ClaudeCode.query("What is 2 + 2?")
   IO.puts(result)  # => "4"
   ```

2. **Multi-Turn Conversations** - Context preservation:
   ```elixir
   {:ok, session} = ClaudeCode.start_link()
   ClaudeCode.stream(session, "My language is Elixir") |> Stream.run()
   ClaudeCode.stream(session, "What's my language?") |> ClaudeCode.Stream.text_content() |> Enum.join()
   # => "Your language is Elixir"
   ```

3. **File Operations** - Claude's built-in tools:
   ```elixir
   ClaudeCode.stream(session, "Review my code", allowed_tools: ["Read", "Grep"])
   |> ClaudeCode.Stream.collect()
   ```

4. **Specialized Agents** - Role-based assistants:
   ```elixir
   agents = %{
     "code-reviewer" => %{
       "description" => "Reviews code",
       "prompt" => "You are a code reviewer",
       "tools" => ["Read", "Grep"],
       "model" => "sonnet"
     }
   }
   {:ok, session} = ClaudeCode.start_link(agents: agents, agent: "code-reviewer")
   ```

5. **Real-Time Streaming** - LiveView integration:
   ```elixir
   {:ok, session} = ClaudeCode.start_link()
   session
   |> ClaudeCode.stream(msg, include_partial_messages: true)
   |> ClaudeCode.Stream.text_deltas()
   |> Enum.each(&send(parent, {:chunk, &1}))
   ```

6. **Tool Monitoring** - Logging/auditing tool execution:
   ```elixir
   callback = fn event ->
     Logger.info("Tool #{event.name}", result: event.result)
   end
   {:ok, session} = ClaudeCode.start_link(tool_callback: callback)
   ```

### Phoenix/LiveView Integration Patterns

**HTTP Controller Pattern:**
```elixir
def ask(conn, %{"prompt" => prompt}) do
  response =
    :assistant
    |> ClaudeCode.stream(prompt)
    |> ClaudeCode.Stream.final_text()
  json(conn, %{response: response})
end
```

**LiveView Real-Time Streaming:**
```elixir
def handle_event("send", %{"message" => msg}, socket) do
  parent = self()
  Task.start(fn ->
    :assistant
    |> ClaudeCode.stream(msg, include_partial_messages: true)
    |> ClaudeCode.Stream.text_deltas()
    |> Enum.each(&send(parent, {:chunk, &1}))
    send(parent, :complete)
  end)
  {:noreply, assign(socket, streaming: true)}
end

def handle_info({:chunk, chunk}, socket) do
  {:noreply, assign(socket, response: socket.assigns.response <> chunk)}
end

def handle_info(:complete, socket) do
  {:noreply, assign(socket, streaming: false)}
end
```

### Concurrent Session Handling

**Approach:**
- One Port (CLI subprocess) per Session GenServer
- Multiple sessions = multiple CLI processes
- Within a session: sequential query execution (requests queued)
- Across sessions: true parallelism via GenServers

**Example:**
```elixir
{ClaudeCode.Supervisor, [
  [name: :reviewer1],
  [name: :reviewer2],
  [name: :reviewer3]
]}

# 3 parallel code reviews
Task.async(fn -> ClaudeCode.stream(:reviewer1, code1) |> Enum.to_list() end)
Task.async(fn -> ClaudeCode.stream(:reviewer2, code2) |> Enum.to_list() end)
Task.async(fn -> ClaudeCode.stream(:reviewer3, code3) |> Enum.to_list() end)
|> Task.await_many()
```

**Limitations:**
- Within a single session, queries are serialized (FIFO queue)
- CLI subprocess is single-threaded
- Concurrent calls to same session are queued automatically

### Testing Support and Helpers

**ClaudeCode.Test Module (Req.Test style):**

1. **Setup:**
   ```elixir
   # config/test.exs
   config :claude_code, adapter: {ClaudeCode.Test, ClaudeCode}

   # test/test_helper.exs
   ExUnit.start()
   Supervisor.start_link([ClaudeCode.Test], strategy: :one_for_one)
   ```

2. **Stub Registration:**
   ```elixir
   # Function stub - dynamic responses
   ClaudeCode.Test.stub(ClaudeCode, fn query, opts ->
     [
       ClaudeCode.Test.text("Response to: #{query}"),
       ClaudeCode.Test.result()
     ]
   end)

   # Static stub - same response always
   ClaudeCode.Test.stub(ClaudeCode, [
     ClaudeCode.Test.text("Fixed response"),
     ClaudeCode.Test.result()
   ])
   ```

3. **Message Builders:**
   - `text/2` - Text content
   - `tool_use/3` - Tool invocation
   - `tool_result/2` - Tool result (strings or maps auto-encoded)
   - `thinking/2` - Extended thinking blocks
   - `result/2` - Final result message
   - `system/1` - System initialization

4. **Process Isolation:**
   - Built on `NimbleOwnership` (similar to Mox)
   - Each test process owns its stubs
   - Allow spawned processes: `ClaudeCode.Test.allow(ClaudeCode, self(), pid)`
   - Shared mode: `ClaudeCode.Test.set_mode_to_shared()` for integration tests

5. **Multiple Stub Names:**
   ```elixir
   ClaudeCode.Test.stub(MyApp.CodeReviewer, [...])
   ClaudeCode.Test.stub(MyApp.DocWriter, [...])
   {:ok, reviewer} = ClaudeCode.start_link(adapter: {ClaudeCode.Test, MyApp.CodeReviewer})
   {:ok, writer} = ClaudeCode.start_link(adapter: {ClaudeCode.Test, MyApp.DocWriter})
   ```

**Factory Support (ClaudeCode.Test.Factory):**
- Generates realistic test data
- Auto-generates IDs, timestamps, session IDs
- Content block factories
- Stream event factories for partial messages

### Cost Tracking/Monitoring

**Response Structure:**
ResultMessage includes usage data:
```elixir
%{
  input_tokens: 100,
  output_tokens: 50,
  cache_creation_input_tokens: 0,
  cache_read_input_tokens: 0,
  server_tool_use: %{web_search_requests: 0}
}
```

**Access Pattern:**
```elixir
{:ok, result} = ClaudeCode.query("What is Elixir?")
IO.puts("Tokens: #{result.usage.input_tokens} in, #{result.usage.output_tokens} out")

# Or from stream
stream
|> ClaudeCode.stream("Query")
|> Enum.find_value(fn
  %ClaudeCode.Message.ResultMessage{usage: usage} -> usage
  _ -> nil
end)
```

**Token-Based Cost Calculation:**
- Input token cost: usage varies by model
- Output token cost: usage varies by model
- Cache benefits: reduced cost for cached inputs
- Web search cost: tracked separately in `server_tool_use`

---

## Extensibility

### Custom System Prompts

**Two Methods:**

1. **Override (replace):**
   ```elixir
   {:ok, session} = ClaudeCode.start_link(
     system_prompt: "You are an expert Elixir developer"
   )
   ```

2. **Append (extend):**
   ```elixir
   {:ok, session} = ClaudeCode.start_link(
     append_system_prompt: "Focus on performance optimization"
   )
   ```

**Per-Query Override:**
```elixir
ClaudeCode.stream(session, prompt, system_prompt: "New instructions")
```

### Callbacks/Hooks System

**Tool Callback (Post-Execution):**
```elixir
callback = fn event ->
  # event: {name, input, result, is_error, tool_use_id, timestamp}
  Logger.info("Tool execution", tool: event.name, error: event.is_error)
end

{:ok, session} = ClaudeCode.start_link(tool_callback: callback)
```

**Callback Characteristics:**
- Invoked asynchronously via Task (non-blocking)
- Correlates tool uses with results
- Prevents callback errors from crashing session
- Useful for logging, auditing, metrics

**No Middleware System:**
- No request/response interceptors
- No built-in hook points for customization
- Would require custom adapters for advanced scenarios

### Prompt Caching Support

**Availability:** Supported via Claude API features (transparent through CLI)

**Configuration:**
- Pass `:betas` option to enable beta features: `betas: ["interleaved-thinking-2025-05-14"]`
- CLI manages cache headers automatically
- Prompt caching transparent to SDK (handled by API)

**Cost Impact:**
- Cached tokens cost 10% of normal rate
- Track via `cache_creation_input_tokens` and `cache_read_input_tokens` in usage

### HTTP Middleware Customization

**No Direct HTTP Customization:**
- SDK delegates all HTTP to Claude CLI
- Cannot customize HTTP client, headers, retries
- CLI handles all network concerns

**Workaround if Needed:**
- Custom adapter implementation (extends Adapter behaviour)
- Would need to manage Port communication or alternative transport
- Not officially supported

---

## Comparison & Context

### vs Claude Code SDK (the CLI tool)

**Claude Code SDK (CLI):**
- Standalone tool for interactive terminal usage
- Supports file operations, shell commands
- Used by developers directly
- Manual session management via CLI
- Focus on agent tooling

**claude_code Hex Package (This SDK):**
- Elixir library for programmatic access
- Wraps the CLI in Elixir abstraction
- Adds OTP supervision, streaming, testing
- Programmatically queryable
- Focus on integration with Elixir apps

**Relationship:**
- `claude_code` hex package REQUIRES the Claude Code CLI to be installed
- Package is a "control layer" over the CLI
- Adds Elixir-specific patterns (GenServers, Streams, Supervision)
- Enables programmatic, fault-tolerant AI integration

### vs Direct Anthropic API Usage

**Direct API:**
- Full control over HTTP client
- Can implement custom retry logic
- Detailed error handling
- Manual request/response management
- Works with any language/framework

**claude_code SDK:**
- Leverages Claude Code CLI features (tools, agents, permissions)
- Built-in streaming with Elixir Streams
- OTP supervision for production reliability
- Higher-level abstractions (Sessions, message types)
- Testing support included
- Automatic tool callback correlation

**Trade-offs:**
- SDK costs complexity (1 extra process layer)
- SDK gains OTP integration and features
- SDK requires CLI (can't use direct API if CLI unavailable)

### Could It Work with Other Claude Code-Like Agents?

**Technical Feasibility:** Limited

**Why:**
- CLI subprocess communication is hardcoded to Claude CLI
- Message format is specific to Claude Code CLI output
- Port-based communication assumes Claude CLI behavior
- Session ID extraction from specific message types

**To Support Other Agents:**
- Would need new adapter implementation per agent
- Adapter would need to handle subprocess/API communication for that agent
- Message types might differ (would need new parsing)
- Not a design goal of current SDK

**Flexibility:**
- Adapter pattern allows custom implementations
- But practical implementation would require significant work
- Better to maintain separate SDKs for different agents

---

## Limitations & Maintenance

### Known Limitations

1. **Sequential Queries per Session:**
   - Single CLI subprocess is single-threaded
   - Multiple queries to same session are queued (FIFO)
   - Workaround: use multiple supervised sessions

2. **No Direct API Access:**
   - Cannot bypass Claude CLI
   - If CLI is unavailable/broken, SDK cannot function
   - Dependency on external binary

3. **Platform Support:**
   - Requires Claude Code CLI installed on system
   - CLI availability varies by platform
   - No pure Elixir fallback

4. **No HTTP Customization:**
   - Cannot customize HTTP client, timeouts, retries
   - All HTTP concerns delegated to CLI
   - Difficult to diagnose network issues

5. **Streaming Error Handling:**
   - Errors thrown during stream consumption
   - No graceful error propagation until stream is consumed
   - Requires try/catch blocks

6. **Session State Limitations:**
   - Conversation history managed by CLI
   - Cannot inspect or manipulate history
   - Limited to what CLI provides

7. **MCP Optional Dependency:**
   - Requires `hermes_mcp` (~> 0.14)
   - Not included by default
   - Adds external dependency

### Unsupported Claude API Features

Based on codebase analysis, no explicit gaps found for common features. SDK supports:
- All standard Claude models
- Tool use and MCP integration
- Extended thinking (thinking blocks)
- Structured output (JSON schema)
- Vision (via tool integration)
- Batch processing capabilities (if CLI supports it)

**Potential gaps:**
- Advanced model-specific features (may not be exposed by CLI)
- Custom fine-tuned models (unknown if supported by CLI)
- WebSocket or polling modes (CLI uses streaming JSON)

### Version Requirements

**Minimum Versions:**
- **Elixir:** 1.18+ (required, specified in mix.exs)
- **Erlang/OTP:** 27+ (via Elixir requirement)
- **Claude Code CLI:** Latest (no version pinning in SDK)

**Dependencies:**
- `:jason` ~> 1.4 - JSON parsing
- `:nimble_options` ~> 1.0 - Options validation
- `:nimble_ownership` ~> 1.0 - Test process isolation
- `:telemetry` ~> 1.2 - Metrics (for future use)
- `:hermes_mcp` ~> 0.14 - MCP support (optional)

**Development Dependencies:**
- Styler, Credo, Dialyxir - Code quality
- ExCoveralls - Test coverage
- Mox - Mocking (for tests)
- StreamData - Property-based testing

### Maintenance Status

**Project Health:**
- **Active Maintenance:** Yes
- **Latest Release:** 0.13.2 (January 8, 2026)
- **Commit Frequency:** Recent activity with feature additions
- **Test Coverage:** Comprehensive (ExCoveralls configured)
- **Code Quality:** Strict (Credo, Dialyzer, Styler enforced)

**Community:**
- MIT Licensed - open source
- Published on Hex.pm
- GitHub repository with issue tracking
- Contributing guide present
- Regular changelog maintenance

**Development Practices:**
- TDD approach (tests written first)
- Code quality checks mandatory (`mix quality` alias)
- Semantic versioning
- Feature planning tracked (docs/proposals/FEATURE_MATRIX.md)

**Roadmap Indicators:**
- v0.13 adds comprehensive testing support
- v0.12 added stream collection helpers
- v0.11 added session forking
- Planned features: conversation branching improvements

**Breaking Changes:**
- v0.13.1: Simplified test stub naming (minor breaking)
- v0.12.0: Renamed `buffered_text/1` to `final_text/1`
- Generally good backward compatibility

**Support Quality:**
- Excellent documentation with guides
- CLAUDE.md for development context
- Comprehensive docstrings
- Examples directory
- Integration guides (Phoenix, MCP, testing)

---

## Key Questions Answered

### How does this compare with something like Claude Code SDK?

**Key Difference:**
- **Claude Code SDK (CLI)** is a standalone terminal tool for developers to interact with Claude directly
- **claude_code hex package** is an Elixir library that wraps and controls the CLI programmatically

**The Relationship:**
- The hex package is NOT a replacement for the Claude Code CLI
- It REQUIRES the CLI to be installed
- It acts as a "control layer" that spawns the CLI as a subprocess and communicates with it
- It adds Elixir-specific features: OTP supervision, Stream abstractions, testing helpers

**Value Add:**
- Production-ready patterns (GenServers, Supervisors)
- Fault tolerance and automatic restarts
- Native Elixir streaming
- Built-in testing support
- Phoenix/LiveView integration patterns

### What does this package do in a brief summary?

The `claude_code` hex package is an Elixir SDK that provides programmatic access to Claude Code CLI through OTP primitives. It spawns the `claude` command as a supervised subprocess, communicates via streaming JSON, and exposes a functional/GenServer API for building AI agents in Elixir applications. Key features include persistent sessions, native Elixir Streams, OTP supervision for fault tolerance, comprehensive testing support, and optional MCP integration.

### Could it be modified to work with other Claude Code-like agents?

**Short Answer:** Technically possible but not practical.

**Why:**
- The adapter pattern provides extensibility hooks
- However, the SDK is tightly coupled to Claude CLI's:
  - Message format (line-delimited streaming JSON)
  - Session ID extraction logic
  - Tool invocation patterns
  - CLI command structure and flags

**To Support Other Agents:**
- Would need custom Adapter implementation per agent
- Would need to rewrite message parsing if format differs
- Would need to handle different tool/MCP protocols
- Significant development effort required

**Better Approach:**
- Maintain separate SDKs for different agents
- Use the `claude_code` package as a design reference
- Reuse architectural patterns (GenServers, Streams, Testing) but adapt to specific agent APIs

### How is it architected?

**Architecture Summary:**

**Layer 1: CLI Subprocess Management**
- Port-based communication with `claude` command
- Line-delimited JSON streaming (stdin/stdout)
- Adapter behaviour for extensibility

**Layer 2: Session Management (GenServer)**
- One GenServer per Claude session
- Lazy adapter initialization
- Request queueing (FIFO)
- Subscriber pattern for message distribution

**Layer 3: Streaming Abstraction**
- Native Elixir Streams (`Stream.resource/3`)
- Pull-based message consumption
- 12+ stream helpers for filtering and transformation

**Layer 4: Supervision (OTP)**
- ClaudeCode.Supervisor for managing multiple named sessions
- Automatic restart on crashes
- Fault isolation between sessions

**Layer 5: Testing Infrastructure**
- Test adapter for mocking
- Req.Test-style stub API
- Process isolation via NimbleOwnership

**Key Design Patterns:**
1. **Adapter Pattern** - Pluggable backend (CLI vs Test)
2. **GenServer State Machine** - Session lifecycle management
3. **Lazy Evaluation** - Streams only execute on consumption
4. **Request/Subscriber** - Async message distribution
5. **Supervision Tree** - OTP fault tolerance

**Data Flow:**
```
User Code
  ↓
ClaudeCode.stream/3
  ↓
Session GenServer (queues request)
  ↓
Adapter (sends JSON to CLI via Port)
  ↓
Claude CLI subprocess (communicates with Anthropic API)
  ↓
Adapter (receives JSON, parses messages)
  ↓
Session GenServer (dispatches to subscribers)
  ↓
Stream (pulls messages, transforms)
  ↓
User Code (consumes with Enum)
```

---

## Summary Table

| Aspect | Details |
|--------|---------|
| **Core Purpose** | Elixir SDK for programmatic Claude Code CLI access |
| **Abstraction Level** | High-level OTP primitives (GenServers, Streams, Supervisors) |
| **API Style** | Functional + GenServer state management |
| **Communication** | Port-based subprocess (not direct HTTP) |
| **Streaming** | Native Elixir Streams with 12+ helpers |
| **Sessions** | GenServer-based with automatic queueing |
| **Supervision** | Full OTP supervision support via ClaudeCode.Supervisor |
| **Testing** | Req.Test-style stubs with process isolation |
| **Tool Support** | Built-in tools + optional MCP integration |
| **Callbacks** | Tool execution callbacks (post-execution) |
| **Performance** | Persistent CLI connection, no startup overhead per query |
| **Concurrency** | Per-session sequential; cross-session parallel |
| **Extensibility** | Via Adapter behaviour, custom system prompts |
| **Maturity** | Stable, active maintenance, comprehensive docs |
| **Requirements** | Elixir 1.18+, Claude Code CLI installed |
| **Code Size** | ~9,249 lines across 31 modules |
| **License** | MIT |

---

## Conclusion

The `claude_code` hex package is a well-architected, production-ready Elixir SDK that successfully bridges Claude Code CLI with Elixir/OTP. Its design demonstrates strong understanding of both Claude's capabilities and Elixir's strengths. The package is actively maintained, well-tested, and provides excellent developer experience through comprehensive documentation and testing support.

**Best For:**
- Elixir/Phoenix applications needing AI integration
- Production systems requiring fault tolerance
- Real-time streaming use cases (LiveView)
- Teams already using Claude Code CLI
- Developers who value OTP patterns

**Not Ideal For:**
- Non-Elixir applications
- Scenarios requiring direct HTTP customization
- Environments where CLI cannot be installed
- Use cases needing other AI providers

**Overall Assessment:** A high-quality, purpose-built SDK that successfully adapts Claude Code CLI for Elixir applications with production-grade reliability and excellent developer ergonomics.
