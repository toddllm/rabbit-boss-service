defmodule BossService.Application do
  @moduledoc """
  Boss Service OTP Application

  Manages boss AI, behavior trees, and instance lifecycle.
  Each boss instance runs in its own supervised GenServer process.
  """
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Boss definition cache
      {BossService.BossRegistry, []},

      # Dynamic supervisor for boss instances
      {DynamicSupervisor, strategy: :one_for_one, name: BossService.BossSupervisor},

      # Boss instance manager
      {BossService.InstanceManager, []},

      # Behavior tree executor pool
      {BossService.BehaviorTreePool, []},

      # HTTP API
      {Plug.Cowboy, scheme: :http, plug: BossService.Router, options: [port: port()]}
    ]

    opts = [strategy: :one_for_one, name: BossService.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp port do
    String.to_integer(System.get_env("PORT", "8005"))
  end
end
