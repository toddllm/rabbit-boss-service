defmodule BossService.InstanceManager do
  @moduledoc """
  Manages boss instance lifecycle: spawning, despawning, tracking.
  """
  use GenServer
  require Logger
  alias BossService.BossInstance

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Spawn a new boss instance
  """
  def spawn_boss(boss_id, position \\ %{x: 0, y: 0, z: 0}) do
    GenServer.call(__MODULE__, {:spawn_boss, boss_id, position})
  end

  @doc """
  Despawn a boss instance
  """
  def despawn_boss(instance_id) do
    GenServer.call(__MODULE__, {:despawn_boss, instance_id})
  end

  @doc """
  Get all active boss instances
  """
  def list_instances do
    GenServer.call(__MODULE__, :list_instances)
  end

  @doc """
  Get specific instance info
  """
  def get_instance(instance_id) do
    GenServer.call(__MODULE__, {:get_instance, instance_id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # Track all active instances
    {:ok, %{instances: %{}}}
  end

  @impl true
  def handle_call({:spawn_boss, boss_id, position}, _from, state) do
    instance_id = UUID.uuid4()

    # Start boss instance under dynamic supervisor
    case DynamicSupervisor.start_child(
           BossService.BossSupervisor,
           {BossInstance, [instance_id: instance_id, boss_id: boss_id, position: position]}
         ) do
      {:ok, pid} ->
        instance_info = %{
          instance_id: instance_id,
          boss_id: boss_id,
          pid: pid,
          position: position,
          spawned_at: System.system_time(:millisecond)
        }

        new_instances = Map.put(state.instances, instance_id, instance_info)

        Logger.info("Spawned boss #{boss_id} at #{inspect(position)} (#{instance_id})")
        {:reply, {:ok, instance_id}, %{state | instances: new_instances}}

      {:error, reason} ->
        Logger.error("Failed to spawn boss #{boss_id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:despawn_boss, instance_id}, _from, state) do
    case Map.get(state.instances, instance_id) do
      nil ->
        {:reply, {:error, "Instance not found"}, state}

      instance_info ->
        # Terminate the boss process
        DynamicSupervisor.terminate_child(BossService.BossSupervisor, instance_info.pid)

        new_instances = Map.delete(state.instances, instance_id)

        Logger.info("Despawned boss instance #{instance_id}")
        {:reply, :ok, %{state | instances: new_instances}}
    end
  end

  @impl true
  def handle_call(:list_instances, _from, state) do
    instances_list = Map.values(state.instances)
    {:reply, instances_list, state}
  end

  @impl true
  def handle_call({:get_instance, instance_id}, _from, state) do
    instance = Map.get(state.instances, instance_id)
    {:reply, instance, state}
  end
end
