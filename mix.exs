defmodule BossService.MixProject do
  use Mix.Project

  def project do
    [
      app: :boss_service,
      version: "0.1.0",
      elixir: "~> 1.14",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {BossService.Application, []}
    ]
  end

  defp deps do
    [
      # HTTP server
      {:plug_cowboy, "~> 2.6"},
      {:plug, "~> 1.14"},

      # JSON encoding/decoding
      {:jason, "~> 1.4"},

      # HTTP client for calling Combat Service
      {:httpoison, "~> 2.1"},

      # Redis for boss instance state
      {:redix, "~> 1.2"},

      # PostgreSQL for boss definitions
      {:postgrex, "~> 0.17"},
      {:ecto_sql, "~> 3.10"},
      {:ecto, "~> 3.10"},

      # UUID generation
      {:uuid, "~> 1.1"}
    ]
  end
end
