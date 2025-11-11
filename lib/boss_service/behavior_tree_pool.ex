defmodule BossService.BehaviorTreePool do
  @moduledoc """
  Worker pool for executing behavior trees.

  In production, this would use a pooling library like Poolboy
  for parallel behavior tree evaluation across many boss instances.

  For now, this is a simple supervisor stub.
  """
  use Supervisor

  def start_link(opts) do
    Supervisor.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    children = [
      # Would spawn worker processes here
      # For now, behavior trees execute in-process
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end
end
