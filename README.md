# MyClaudeApp

An Elixir application demonstrating integration with the [ClaudeCode SDK](https://hex.pm/packages/claude_code) for building AI agents powered by Claude.

This project showcases how to use Elixir's native streaming capabilities and GenServer infrastructure to interact with Claude AI through the official Elixir SDK.

## Prerequisites

- Elixir 1.18+ (recommend using [asdf](https://asdf-vm.com/))
- Erlang/OTP 27
- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code)
- Anthropic API key (set as `ANTHROPIC_API_KEY` environment variable) OR Claude subscription

## Installation

1. Clone this repository:
```bash
git clone https://github.com/YOUR_USERNAME/my_claude_app.git
cd my_claude_app
```

2. Install dependencies:
```bash
mix deps.get
```

3. Set up authentication (choose one):
```bash
# Option A: Use API key
export ANTHROPIC_API_KEY="sk-ant-your-api-key-here"

# Option B: Use Claude subscription
claude  # Then type /login
```

## Usage

Start an interactive Elixir shell:
```bash
iex -S mix
```

### Simple Query

```elixir
# One-off question
{:ok, response} = ClaudeCode.query("What's 2 + 2?")
IO.puts(response.result)  # "2 + 2 = 4."
```

### Multi-turn Conversation

```elixir
# Start a session for ongoing conversation
{:ok, session} = ClaudeCode.start_link()

# First question
session
|> ClaudeCode.stream("What's the capital of France?")
|> ClaudeCode.Stream.final_text()

# Claude remembers context
session
|> ClaudeCode.stream("What about Germany?")
|> ClaudeCode.Stream.final_text()

ClaudeCode.stop(session)
```

### Streaming Responses

```elixir
{:ok, session} = ClaudeCode.start_link()

session
|> ClaudeCode.stream("Explain Elixir GenServers")
|> ClaudeCode.Stream.text_content()
|> Enum.each(&IO.write/1)
```

## Dependencies

This project uses:
- [`claude_code`](https://hex.pm/packages/claude_code) (~> 0.13) - Elixir SDK for Claude AI

## Testing

```bash
mix test
```

## Learn More

- [ClaudeCode SDK Documentation](https://hexdocs.pm/claude_code)
- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code)
- [Elixir Documentation](https://elixir-lang.org/docs.html)

## License

MIT

