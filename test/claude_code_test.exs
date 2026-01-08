defmodule MyClaudeAppTest do
  use ExUnit.Case
  doctest MyClaudeApp

  test "greets the world" do
    assert MyClaudeApp.hello() == :world
  end
end
