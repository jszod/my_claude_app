# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is an Elixir application that integrates with the ClaudeCode SDK (`claude_code` hex package v0.13+). The project demonstrates how to build AI agents using Claude through Elixir's native streaming and GenServer infrastructure.

**Important naming context:**
- The app name is `:my_claude_app` (defined in mix.exs)
- The main module is `MyClaudeApp` (in lib/claude_code.ex)
- The `claude_code` dependency provides the `ClaudeCode` module for AI interactions
- These are separate namespaces - do not confuse the local `MyClaudeApp` module with the dependency's `ClaudeCode` module

## Development Commands

```bash
# Start interactive shell with project loaded
iex -S mix

# Fetch/update dependencies
mix deps.get

# Run tests
mix test

# Format code
mix format

# Compile the project
mix compile
```

## Working with ClaudeCode SDK

### Basic Usage in IEx

```elixir
# Simple one-off query (returns result struct)
{:ok, response} = ClaudeCode.query("What's 2 + 2?")
response.result  # Access the text response
response.total_cost_usd  # Check API cost
response.session_id  # For resuming conversations

# Multi-turn conversations with sessions
{:ok, session} = ClaudeCode.start_link()

# Stream responses
session
|> ClaudeCode.stream("Explain Elixir GenServers")
|> ClaudeCode.Stream.text_content()
|> Enum.each(&IO.write/1)

# Context is preserved across queries
session
|> ClaudeCode.stream("Give me an example")
|> ClaudeCode.Stream.final_text()

ClaudeCode.stop(session)
```

### Response Structure

`ClaudeCode.query/2` returns `{:ok, %ClaudeCode.Message.ResultMessage{}}` with fields:
- `result` - The actual text response from Claude
- `is_error` - Boolean indicating if request failed
- `total_cost_usd` - Cost of the API call
- `duration_ms` - Client-side duration
- `usage` - Token usage statistics (input/output/cache tokens)
- `session_id` - For resuming conversations later

**Important**: Don't try to `IO.puts()` the struct directly - use `response.result` to get the text.

## Environment Setup

### Prerequisites
- Elixir 1.18+ (manage with asdf: `asdf install elixir 1.18.4-otp-27`)
- Erlang/OTP 27
- Claude Code CLI installed (`claude --version`)

### Authentication
The ClaudeCode SDK requires authentication via:
- **Option A**: `ANTHROPIC_API_KEY` environment variable with API key
- **Option B**: Claude CLI authentication (`claude` then `/login`)

## Architecture Notes

- **Streaming**: ClaudeCode uses Elixir Streams for real-time responses from the Claude API
- **Sessions**: Backed by GenServers, sessions maintain conversation context and are supervised for fault tolerance
- **Production**: Use `ClaudeCode.Supervisor` to supervise sessions in production apps
- **Phoenix Integration**: Sessions can be named and accessed globally (`:assistant`, `:code_reviewer`, etc.)

## Project Status

**Current State**: Bootstrap/demo project
- Fresh Elixir application with ClaudeCode SDK integrated
- Only contains the default `MyClaudeApp.hello/0` example function
- No real functionality implemented yet
- Ready for development of actual AI agent features

**Repository**: https://github.com/jszod/my_claude_app

## Common Gotchas

1. **Module naming conflict**: The project initially had naming conflicts because:
   - The app was named `:claude_code` (same as the dependency)
   - This caused "redefining module ClaudeCode.MixProject" errors
   - **Solution**: Renamed to `:my_claude_app` / `MyClaudeApp` module

2. **Response struct printing**:
   - `ClaudeCode.query/2` returns a `ResultMessage` struct
   - `IO.puts(response)` will fail with "protocol String.Chars not implemented"
   - **Solution**: Use `response.result` to get the actual text

3. **Elixir version requirement**:
   - ClaudeCode requires Elixir 1.18+
   - Use asdf to upgrade: `asdf install elixir 1.18.4-otp-27` then `asdf set -u elixir 1.18.4-otp-27`

## Potential Next Steps

Some ideas for extending this project:
- Build a custom AI agent with specific system prompts and tools
- Integrate with Phoenix/LiveView for web-based chat interface
- Add custom MCP tools using Hermes
- Implement supervised sessions for production use
- Create tool callbacks for logging/analytics
- Add tests using ClaudeCode.Test stubs
