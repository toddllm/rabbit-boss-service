defmodule BossService.BossRegistry do
  @moduledoc """
  Registry for boss instances using ETS-backed Registry.
  Also maintains boss definition cache.
  """
  use GenServer
  alias BossService.BossDefinitions

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get all boss definitions
  """
  def get_all_bosses do
    GenServer.call(__MODULE__, :get_all_bosses)
  end

  @doc """
  Get specific boss definition
  """
  def get_boss(boss_id) do
    GenServer.call(__MODULE__, {:get_boss, boss_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Start the process registry for boss instances
    {:ok, _} = Registry.start_link(keys: :unique, name: __MODULE__)

    # Cache all boss definitions
    bosses = BossDefinitions.all_bosses()
    bosses_by_id = Map.new(bosses, fn boss -> {boss.boss_id, boss} end)

    {:ok, %{bosses: bosses, bosses_by_id: bosses_by_id}}
  end

  @impl true
  def handle_call(:get_all_bosses, _from, state) do
    {:reply, state.bosses, state}
  end

  @impl true
  def handle_call({:get_boss, boss_id}, _from, state) do
    boss = Map.get(state.bosses_by_id, boss_id)
    {:reply, boss, state}
  end
end
