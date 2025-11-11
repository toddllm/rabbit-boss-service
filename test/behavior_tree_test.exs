defmodule BossService.BehaviorTreeTest do
  use ExUnit.Case, async: true
  alias BossService.BehaviorTree
  alias BossService.BossDefinitions.BehaviorNode

  describe "evaluate_condition/2" do
    test "ability_ready returns true when cooldown expired" do
      now = System.system_time(:millisecond)

      state = %{
        cooldowns: %{
          "flame-breath" => now - 1000
        }
      }

      assert BehaviorTree.evaluate_condition({:ability_ready, "flame-breath"}, state) == true
    end

    test "ability_ready returns false when on cooldown" do
      now = System.system_time(:millisecond)

      state = %{
        cooldowns: %{
          "flame-breath" => now + 5000
        }
      }

      assert BehaviorTree.evaluate_condition({:ability_ready, "flame-breath"}, state) == false
    end

    test "hp_below returns true when HP is below threshold" do
      state = %{
        current_hp: 3000,
        max_hp: 10000
      }

      assert BehaviorTree.evaluate_condition({:hp_below, 50}, state) == true
      assert BehaviorTree.evaluate_condition({:hp_below, 25}, state) == false
    end

    test "hp_above returns true when HP is above threshold" do
      state = %{
        current_hp: 7000,
        max_hp: 10000
      }

      assert BehaviorTree.evaluate_condition({:hp_above, 50}, state) == true
      assert BehaviorTree.evaluate_condition({:hp_above, 80}, state) == false
    end

    test "target_in_range returns true when target exists" do
      state_with_target = %{target_id: "player-123"}
      state_without_target = %{target_id: nil}

      assert BehaviorTree.evaluate_condition({:target_in_range, 5}, state_with_target) == true
      assert BehaviorTree.evaluate_condition({:target_in_range, 5}, state_without_target) == false
    end

    test "enemies_in_range checks aggro table size" do
      state_many = %{aggro_table: %{"p1" => 100, "p2" => 200, "p3" => 150}}
      state_few = %{aggro_table: %{"p1" => 100}}

      assert BehaviorTree.evaluate_condition({:enemies_in_range, 10, 3}, state_many) == true
      assert BehaviorTree.evaluate_condition({:enemies_in_range, 10, 3}, state_few) == false
    end

    test "and condition requires all to be true" do
      state = %{
        current_hp: 3000,
        max_hp: 10000,
        cooldowns: %{},
        target_id: "player-123"
      }

      # Both conditions true
      assert BehaviorTree.evaluate_condition(
               {:and, [{:hp_below, 50}, {:target_in_range, 5}]},
               state
             ) == true

      # One condition false
      assert BehaviorTree.evaluate_condition(
               {:and, [{:hp_below, 20}, {:target_in_range, 5}]},
               state
             ) == false
    end

    test "or condition requires any to be true" do
      state = %{
        current_hp: 3000,
        max_hp: 10000,
        target_id: nil
      }

      # One condition true
      assert BehaviorTree.evaluate_condition(
               {:or, [{:hp_below, 50}, {:target_in_range, 5}]},
               state
             ) == true

      # All conditions false
      assert BehaviorTree.evaluate_condition(
               {:or, [{:hp_below, 20}, {:target_in_range, 5}]},
               state
             ) == false
    end

    test "not condition inverts result" do
      state = %{
        current_hp: 7000,
        max_hp: 10000
      }

      assert BehaviorTree.evaluate_condition({:not, {:hp_below, 50}}, state) == true
      assert BehaviorTree.evaluate_condition({:not, {:hp_below, 80}}, state) == false
    end
  end

  describe "evaluate/2" do
    test "action node returns action immediately" do
      node = %BehaviorNode{
        type: :action,
        action: {:move_toward_target}
      }

      state = %{}

      assert BehaviorTree.evaluate(node, state) == {:action, {:move_toward_target}}
    end

    test "sequence node evaluates condition then returns action" do
      now = System.system_time(:millisecond)

      node = %BehaviorNode{
        type: :sequence,
        condition: {:ability_ready, "flame-breath"},
        action: {:use_ability, "flame-breath"}
      }

      # Condition true - should return action
      state_ready = %{cooldowns: %{"flame-breath" => now - 1000}}
      assert BehaviorTree.evaluate(node, state_ready) == {:action, {:use_ability, "flame-breath"}}

      # Condition false - should return no action
      state_cooldown = %{cooldowns: %{"flame-breath" => now + 5000}}
      assert BehaviorTree.evaluate(node, state_cooldown) == :no_action
    end

    test "selector node returns first succeeding child" do
      now = System.system_time(:millisecond)

      node = %BehaviorNode{
        type: :selector,
        children: [
          # First child - on cooldown, should fail
          %BehaviorNode{
            type: :sequence,
            condition: {:ability_ready, "ultimate"},
            action: {:use_ability, "ultimate"}
          },
          # Second child - ready, should succeed
          %BehaviorNode{
            type: :sequence,
            condition: {:ability_ready, "basic-attack"},
            action: {:use_ability, "basic-attack"}
          },
          # Third child - fallback
          %BehaviorNode{
            type: :action,
            action: {:move_toward_target}
          }
        ]
      }

      state = %{
        cooldowns: %{
          "ultimate" => now + 30000,
          "basic-attack" => now - 1000
        }
      }

      # Should skip first child and return second child's action
      assert BehaviorTree.evaluate(node, state) == {:action, {:use_ability, "basic-attack"}}
    end

    test "selector node returns fallback when all children fail" do
      now = System.system_time(:millisecond)

      node = %BehaviorNode{
        type: :selector,
        children: [
          %BehaviorNode{
            type: :sequence,
            condition: {:ability_ready, "ability1"},
            action: {:use_ability, "ability1"}
          },
          %BehaviorNode{
            type: :sequence,
            condition: {:ability_ready, "ability2"},
            action: {:use_ability, "ability2"}
          },
          %BehaviorNode{
            type: :action,
            action: {:idle}
          }
        ]
      }

      state = %{
        cooldowns: %{
          "ability1" => now + 5000,
          "ability2" => now + 10000
        }
      }

      # All conditional children fail, should return fallback action
      assert BehaviorTree.evaluate(node, state) == {:action, {:idle}}
    end
  end

  describe "complex behavior tree" do
    test "evaluates multi-level tree with phases" do
      now = System.system_time(:millisecond)

      # Simulates a boss behavior tree with phase-based logic
      tree = %BehaviorNode{
        type: :selector,
        children: [
          # Phase 3 ultimate
          %BehaviorNode{
            type: :sequence,
            condition: {:and, [{:hp_below, 33}, {:ability_ready, "ultimate"}]},
            action: {:use_ability, "ultimate"}
          },
          # Phase 2 special
          %BehaviorNode{
            type: :sequence,
            condition: {:and, [{:hp_below, 66}, {:ability_ready, "special"}]},
            action: {:use_ability, "special"}
          },
          # Basic attack
          %BehaviorNode{
            type: :sequence,
            condition: {:target_in_range, 5},
            action: {:basic_attack}
          },
          # Chase
          %BehaviorNode{
            type: :action,
            action: {:move_toward_target}
          }
        ]
      }

      # Boss at 30% HP with ultimate ready
      state_phase3 = %{
        current_hp: 15000,
        max_hp: 50000,
        cooldowns: %{"ultimate" => now - 1000},
        target_id: "player-123"
      }

      assert BehaviorTree.evaluate(tree, state_phase3) == {:action, {:use_ability, "ultimate"}}

      # Boss at 60% HP with special ready
      state_phase2 = %{
        current_hp: 30000,
        max_hp: 50000,
        cooldowns: %{
          "ultimate" => now + 60000,
          "special" => now - 1000
        },
        target_id: "player-123"
      }

      assert BehaviorTree.evaluate(tree, state_phase2) == {:action, {:use_ability, "special"}}

      # Boss at 80% HP, all abilities on cooldown, target in range
      state_basic = %{
        current_hp: 40000,
        max_hp: 50000,
        cooldowns: %{
          "ultimate" => now + 60000,
          "special" => now + 15000
        },
        target_id: "player-123"
      }

      assert BehaviorTree.evaluate(tree, state_basic) == {:action, {:basic_attack}}

      # No target - should chase
      state_chase = %{
        current_hp: 40000,
        max_hp: 50000,
        cooldowns: %{},
        target_id: nil
      }

      assert BehaviorTree.evaluate(tree, state_chase) == {:action, {:move_toward_target}}
    end
  end
end
