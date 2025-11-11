defmodule BossService.BossInstance do
  @moduledoc """
  GenServer for managing a single boss instance.

  Each spawned boss gets its own process that:
  - Maintains boss state (HP, phase, cooldowns)
  - Executes behavior tree every tick
  - Handles damage/healing
  - Manages phase transitions
  - Publishes events
  """
  use GenServer
  require Logger
  alias BossService.{BossDefinitions, BehaviorTree}

  defstruct [
    :instance_id,
    :boss_id,
    :definition,
    :current_hp,
    :max_hp,
    :current_phase,
    :position,
    :target_id,
    :cooldowns,
    :buffs,
    :debuffs,
    :spawned_at,
    :last_combat,
    :aggro_table,
    :state
  ]

  # Client API

  def start_link(opts) do
    instance_id = Keyword.fetch!(opts, :instance_id)
    GenServer.start_link(__MODULE__, opts, name: via_tuple(instance_id))
  end

  defp via_tuple(instance_id) do
    {:via, Registry, {BossService.BossRegistry, instance_id}}
  end

  @doc """
  Apply damage to boss
  """
  def take_damage(instance_id, damage_amount, attacker_id) do
    GenServer.call(via_tuple(instance_id), {:take_damage, damage_amount, attacker_id})
  end

  @doc """
  Get boss current state
  """
  def get_state(instance_id) do
    GenServer.call(via_tuple(instance_id), :get_state)
  end

  @doc """
  Force boss to use ability
  """
  def use_ability(instance_id, ability_id) do
    GenServer.cast(via_tuple(instance_id), {:use_ability, ability_id})
  end

  @doc """
  Update boss target
  """
  def set_target(instance_id, target_id) do
    GenServer.cast(via_tuple(instance_id), {:set_target, target_id})
  end

  # Server Callbacks

  @impl true
  def init(opts) do
    instance_id = Keyword.fetch!(opts, :instance_id)
    boss_id = Keyword.fetch!(opts, :boss_id)
    position = Keyword.get(opts, :position, %{x: 0, y: 0, z: 0})

    definition = BossDefinitions.get_boss(boss_id)

    if definition == nil do
      {:stop, {:error, "Boss not found: #{boss_id}"}}
    else
      state = %__MODULE__{
        instance_id: instance_id,
        boss_id: boss_id,
        definition: definition,
        current_hp: definition.base_stats.max_health,
        max_hp: definition.base_stats.max_health,
        current_phase: 1,
        position: position,
        target_id: nil,
        cooldowns: %{},
        buffs: [],
        debuffs: [],
        spawned_at: System.system_time(:millisecond),
        last_combat: nil,
        aggro_table: %{},
        state: :idle
      }

      # Start AI tick loop
      schedule_ai_tick()

      Logger.info("Boss spawned: #{boss_id} (#{instance_id})")
      {:ok, state}
    end
  end

  @impl true
  def handle_call({:take_damage, damage_amount, attacker_id}, _from, state) do
    # Update aggro
    new_aggro_table = Map.update(state.aggro_table, attacker_id, damage_amount, &(&1 + damage_amount))

    # Calculate new HP
    new_hp = max(0, state.current_hp - damage_amount)
    hp_percent = new_hp / state.max_hp * 100

    # Check for phase transition
    new_phase = determine_phase(state.definition.phases, hp_percent)
    phase_changed = new_phase != state.current_phase

    # Update state
    updated_state = %{
      state
      | current_hp: new_hp,
        current_phase: new_phase,
        aggro_table: new_aggro_table,
        last_combat: System.system_time(:millisecond),
        state: :combat
    }

    # Publish events
    if phase_changed do
      publish_phase_change(state.instance_id, new_phase)
    end

    if new_hp <= 0 do
      publish_boss_death(state)
      {:stop, :normal, {:ok, :boss_defeated}, updated_state}
    else
      {:reply, {:ok, %{current_hp: new_hp, phase: new_phase}}, updated_state}
    end
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    response = %{
      instance_id: state.instance_id,
      boss_id: state.boss_id,
      name: state.definition.name,
      current_hp: state.current_hp,
      max_hp: state.max_hp,
      hp_percent: state.current_hp / state.max_hp * 100,
      current_phase: state.current_phase,
      position: state.position,
      state: state.state,
      cooldowns: state.cooldowns,
      buffs: state.buffs,
      debuffs: state.debuffs
    }

    {:reply, {:ok, response}, state}
  end

  @impl true
  def handle_cast({:use_ability, ability_id}, state) do
    case execute_ability(state, ability_id) do
      {:ok, new_state} ->
        {:noreply, new_state}

      {:error, reason} ->
        Logger.warning("Failed to use ability #{ability_id}: #{reason}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_cast({:set_target, target_id}, state) do
    {:noreply, %{state | target_id: target_id}}
  end

  @impl true
  def handle_info(:ai_tick, state) do
    # Execute behavior tree
    new_state = execute_behavior_tree(state)

    # Decay aggro for players not in combat
    new_state = decay_aggro(new_state)

    # Update cooldowns
    new_state = update_cooldowns(new_state)

    # Schedule next tick
    schedule_ai_tick()

    {:noreply, new_state}
  end

  # Private Functions

  defp schedule_ai_tick do
    # AI ticks every 100ms
    Process.send_after(self(), :ai_tick, 100)
  end

  defp determine_phase(phases, hp_percent) do
    phases
    |> Enum.reverse()
    |> Enum.find(fn phase -> hp_percent <= phase.hp_threshold end)
    |> case do
      nil -> 1
      phase -> phase.phase_number
    end
  end

  defp execute_behavior_tree(state) do
    # Get current phase behavior tree
    behavior_tree = state.definition.behavior_tree

    # Execute tree and get action
    case BehaviorTree.evaluate(behavior_tree, state) do
      {:action, action} ->
        execute_action(state, action)

      :no_action ->
        state
    end
  end

  defp execute_action(state, {:use_ability, ability_id}) do
    case execute_ability(state, ability_id) do
      {:ok, new_state} -> new_state
      {:error, _} -> state
    end
  end

  defp execute_action(state, {:move_toward_target}) do
    # Simple movement logic - in real game would pathfind
    if state.target_id do
      # Would fetch target position and move toward it
      state
    else
      state
    end
  end

  defp execute_action(state, {:basic_attack}) do
    if state.target_id do
      publish_basic_attack(state)
    end

    state
  end

  defp execute_action(state, _action), do: state

  defp execute_ability(state, ability_id) do
    ability = Enum.find(state.definition.abilities, fn a -> a.ability_id == ability_id end)

    if ability == nil do
      {:error, "Ability not found"}
    else
      cooldown_remaining = Map.get(state.cooldowns, ability_id, 0)

      if cooldown_remaining > 0 do
        {:error, "Ability on cooldown"}
      else
        # Execute ability
        publish_ability_used(state, ability)

        # Set cooldown
        now = System.system_time(:millisecond)
        new_cooldowns = Map.put(state.cooldowns, ability_id, now + ability.cooldown)

        {:ok, %{state | cooldowns: new_cooldowns}}
      end
    end
  end

  defp update_cooldowns(state) do
    now = System.system_time(:millisecond)

    new_cooldowns =
      state.cooldowns
      |> Enum.filter(fn {_ability_id, expires_at} -> expires_at > now end)
      |> Map.new()

    %{state | cooldowns: new_cooldowns}
  end

  defp decay_aggro(state) do
    now = System.system_time(:millisecond)
    time_since_combat = now - (state.last_combat || now)

    if time_since_combat > 10_000 do
      # Reset aggro after 10s out of combat
      %{state | aggro_table: %{}, state: :idle, target_id: nil}
    else
      state
    end
  end

  # Event Publishing

  defp publish_phase_change(instance_id, new_phase) do
    Logger.info("Boss #{instance_id} entered phase #{new_phase}")
    # Would publish to event bus
  end

  defp publish_boss_death(state) do
    Logger.info("Boss defeated: #{state.boss_id} (#{state.instance_id})")

    # Calculate loot
    loot = generate_loot(state.definition.loot_table)

    # Distribute to players based on aggro
    distribute_loot(state.aggro_table, loot)

    # Would publish boss.defeated event
  end

  defp publish_ability_used(state, ability) do
    Logger.debug("Boss #{state.instance_id} used #{ability.ability_id}")
    # Would publish boss.ability-used event with damage/effects
  end

  defp publish_basic_attack(state) do
    Logger.debug("Boss #{state.instance_id} basic attack")
    # Would publish boss.basic-attack event
  end

  defp generate_loot(loot_table) do
    loot_table
    |> Enum.filter(fn item ->
      :rand.uniform(100) <= item.chance
    end)
    |> Enum.map(fn item ->
      %{
        item_id: item.item_id,
        quantity: Map.get(item, :quantity, 1)
      }
    end)
  end

  defp distribute_loot(aggro_table, loot) do
    # Simple distribution - would have more complex logic in real game
    top_contributors =
      aggro_table
      |> Enum.sort_by(fn {_player_id, aggro} -> aggro end, :desc)
      |> Enum.take(5)

    Logger.info("Distributing loot to top contributors: #{inspect(top_contributors)}")
    # Would send loot to players
  end
end
