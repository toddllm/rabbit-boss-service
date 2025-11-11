defmodule BossService.BehaviorTree do
  @moduledoc """
  Behavior tree evaluation engine for boss AI.

  Behavior trees are hierarchical decision structures:
  - Selector nodes: Execute first child that succeeds
  - Sequence nodes: Execute all children in order
  - Action nodes: Execute an action
  - Condition nodes: Check if a condition is met
  """

  alias BossService.BossDefinitions.BehaviorNode

  @doc """
  Evaluate a behavior tree and return the action to execute
  """
  def evaluate(%BehaviorNode{type: :selector, children: children}, state) do
    evaluate_selector(children, state)
  end

  def evaluate(%BehaviorNode{type: :sequence, condition: condition, action: action}, state) do
    if evaluate_condition(condition, state) do
      {:action, action}
    else
      :no_action
    end
  end

  def evaluate(%BehaviorNode{type: :action, action: action}, state) do
    {:action, action}
  end

  def evaluate(_node, _state), do: :no_action

  defp evaluate_selector([], _state), do: :no_action

  defp evaluate_selector([node | rest], state) do
    case evaluate(node, state) do
      {:action, action} -> {:action, action}
      :no_action -> evaluate_selector(rest, state)
    end
  end

  @doc """
  Evaluate a condition against boss state
  """
  def evaluate_condition({:ability_ready, ability_id}, state) do
    cooldown_remaining = Map.get(state.cooldowns, ability_id, 0)
    now = System.system_time(:millisecond)
    cooldown_remaining <= now
  end

  def evaluate_condition({:hp_below, percent}, state) do
    hp_percent = state.current_hp / state.max_hp * 100
    hp_percent <= percent
  end

  def evaluate_condition({:hp_above, percent}, state) do
    hp_percent = state.current_hp / state.max_hp * 100
    hp_percent >= percent
  end

  def evaluate_condition({:target_in_range, range}, state) do
    # Would calculate actual distance in real implementation
    state.target_id != nil
  end

  def evaluate_condition({:enemies_in_range, range, count}, state) do
    # Would count nearby enemies in real implementation
    map_size(state.aggro_table) >= count
  end

  def evaluate_condition({:damage_taken_last_5s, threshold}, state) do
    now = System.system_time(:millisecond)
    time_since_combat = now - (state.last_combat || 0)

    if time_since_combat > 5000 do
      false
    else
      # Would track damage in real implementation
      true
    end
  end

  def evaluate_condition({:and, conditions}, state) do
    Enum.all?(conditions, fn cond -> evaluate_condition(cond, state) end)
  end

  def evaluate_condition({:or, conditions}, state) do
    Enum.any?(conditions, fn cond -> evaluate_condition(cond, state) end)
  end

  def evaluate_condition({:not, condition}, state) do
    not evaluate_condition(condition, state)
  end

  def evaluate_condition(_condition, _state), do: false
end
