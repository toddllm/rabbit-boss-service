defmodule BossService.BossDefinitions do
  @moduledoc """
  Boss definitions for the RABBIT game.

  Each boss has:
  - Stats (HP, damage, resistances)
  - Phases with different behaviors
  - Behavior trees for AI decision making
  - Loot tables
  """

  defstruct [
    :boss_id,
    :name,
    :tier,
    :category,
    :base_stats,
    :phases,
    :behavior_tree,
    :abilities,
    :loot_table,
    :respawn_time,
    :zone_id
  ]

  defmodule Phase do
    @moduledoc "A boss phase with HP threshold and behavior changes"
    defstruct [:phase_number, :hp_threshold, :enrage, :new_abilities, :modifier]
  end

  defmodule BehaviorNode do
    @moduledoc "Node in a behavior tree"
    defstruct [:type, :condition, :action, :children, :priority]
  end

  @doc """
  Get all boss definitions
  """
  def all_bosses do
    [
      warren_guardian(),
      flame_titan(),
      tide_colossus(),
      gold_hoarder_dragon(),
      diamond_sentinel(),
      star_weaver(),
      shadow_court_archon(),
      void_titan(),
      mirda_cosmic_goddess(),
      golden_mirda_omega(),
      demon_king_xaroth(),
      ai_nexus_prime(),
      titanborne_emperor()
    ]
  end

  @doc """
  Warren Guardian - First major boss (Tier 4 requirement)
  """
  def warren_guardian do
    %__MODULE__{
      boss_id: "warren-guardian",
      name: "Warren Guardian",
      tier: 4,
      category: "warren-boss",
      base_stats: %{
        max_health: 10_000,
        attack_power: 150,
        defense: 100,
        move_speed: 8,
        resistances: %{
          "physical" => 20,
          "fire" => 10,
          "water" => 10
        }
      },
      phases: [
        %Phase{
          phase_number: 1,
          hp_threshold: 100,
          enrage: false,
          new_abilities: [],
          modifier: %{}
        },
        %Phase{
          phase_number: 2,
          hp_threshold: 50,
          enrage: true,
          new_abilities: ["ground-slam", "summon-adds"],
          modifier: %{attack_power_multiplier: 1.5, move_speed_multiplier: 1.2}
        }
      ],
      behavior_tree: warren_guardian_behavior(),
      abilities: [
        %{ability_id: "heavy-strike", cooldown: 3000, damage: 200},
        %{ability_id: "protective-aura", cooldown: 15000, duration: 5000},
        %{ability_id: "ground-slam", cooldown: 20000, damage: 300, aoe: true},
        %{ability_id: "summon-adds", cooldown: 30000, count: 3}
      ],
      loot_table: [
        %{item_id: "warren-guardian-token", chance: 100},
        %{item_id: "epic-carrot", chance: 50},
        %{item_id: "rare-gear", chance: 30}
      ],
      respawn_time: 3_600_000,
      zone_id: "central-warren"
    }
  end

  defp warren_guardian_behavior do
    %BehaviorNode{
      type: :selector,
      children: [
        # Priority 1: Use abilities if available
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "ground-slam"},
          action: {:use_ability, "ground-slam"},
          priority: 1
        },
        # Priority 2: Summon adds at 50% HP
        %BehaviorNode{
          type: :sequence,
          condition: {:hp_below, 50},
          action: {:use_ability, "summon-adds"},
          priority: 2
        },
        # Priority 3: Chase and attack player
        %BehaviorNode{
          type: :sequence,
          condition: {:target_in_range, 5},
          action: {:basic_attack},
          priority: 3
        },
        # Priority 4: Move toward player
        %BehaviorNode{
          type: :action,
          action: {:move_toward_target},
          priority: 4
        }
      ]
    }
  end

  @doc """
  Flame Titan - Elemental Fire path boss (Tier 6 requirement)
  """
  def flame_titan do
    %__MODULE__{
      boss_id: "flame-titan",
      name: "Flame Titan",
      tier: 6,
      category: "elemental-boss",
      base_stats: %{
        max_health: 50_000,
        attack_power: 400,
        defense: 200,
        move_speed: 6,
        resistances: %{
          "fire" => 90,
          "ice" => -50,
          "physical" => 30
        }
      },
      phases: [
        %Phase{
          phase_number: 1,
          hp_threshold: 100,
          enrage: false,
          new_abilities: ["flame-wave"],
          modifier: %{}
        },
        %Phase{
          phase_number: 2,
          hp_threshold: 66,
          enrage: false,
          new_abilities: ["meteor-shower"],
          modifier: %{attack_power_multiplier: 1.3}
        },
        %Phase{
          phase_number: 3,
          hp_threshold: 33,
          enrage: true,
          new_abilities: ["inferno-mode"],
          modifier: %{attack_power_multiplier: 2.0, move_speed_multiplier: 1.5}
        }
      ],
      behavior_tree: flame_titan_behavior(),
      abilities: [
        %{ability_id: "flame-breath", cooldown: 5000, damage: 500},
        %{ability_id: "flame-wave", cooldown: 10000, damage: 400, aoe: true},
        %{ability_id: "meteor-shower", cooldown: 20000, damage: 300, count: 5},
        %{ability_id: "inferno-mode", cooldown: 60000, duration: 15000}
      ],
      loot_table: [
        %{item_id: "flame-core", chance: 100, quantity: 15},
        %{item_id: "flame-titan-heart", chance: 25},
        %{item_id: "legendary-gear", chance: 10}
      ],
      respawn_time: 7_200_000,
      zone_id: "volcanic-wasteland"
    }
  end

  defp flame_titan_behavior do
    %BehaviorNode{
      type: :selector,
      children: [
        # Phase 3: Inferno mode
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 33}, {:ability_ready, "inferno-mode"}]},
          action: {:use_ability, "inferno-mode"},
          priority: 1
        },
        # Meteor shower in phase 2+
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 66}, {:ability_ready, "meteor-shower"}]},
          action: {:use_ability, "meteor-shower"},
          priority: 2
        },
        # Flame wave if multiple players nearby
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:enemies_in_range, 10, 3}, {:ability_ready, "flame-wave"}]},
          action: {:use_ability, "flame-wave"},
          priority: 3
        },
        # Flame breath
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "flame-breath"},
          action: {:use_ability, "flame-breath"},
          priority: 4
        },
        # Chase
        %BehaviorNode{
          type: :action,
          action: {:move_toward_target},
          priority: 5
        }
      ]
    }
  end

  @doc """
  Mirda - Cosmic Goddess (Tier 7+ boss)
  """
  def mirda_cosmic_goddess do
    %__MODULE__{
      boss_id: "mirda-cosmic-goddess",
      name: "Mirda, Cosmic Goddess",
      tier: 7,
      category: "deity-boss",
      base_stats: %{
        max_health: 500_000,
        attack_power: 1000,
        defense: 500,
        move_speed: 12,
        resistances: %{
          "physical" => 50,
          "fire" => 50,
          "water" => 50,
          "earth" => 50,
          "cosmic" => 80
        }
      },
      phases: [
        %Phase{
          phase_number: 1,
          hp_threshold: 100,
          enrage: false,
          new_abilities: ["cosmic-ray", "star-field"],
          modifier: %{}
        },
        %Phase{
          phase_number: 2,
          hp_threshold: 75,
          enrage: false,
          new_abilities: ["gravity-well", "constellation-summon"],
          modifier: %{attack_power_multiplier: 1.3}
        },
        %Phase{
          phase_number: 3,
          hp_threshold: 50,
          enrage: false,
          new_abilities: ["black-hole", "time-dilation"],
          modifier: %{attack_power_multiplier: 1.6}
        },
        %Phase{
          phase_number: 4,
          hp_threshold: 25,
          enrage: true,
          new_abilities: ["cosmic-annihilation"],
          modifier: %{attack_power_multiplier: 2.5, move_speed_multiplier: 2.0}
        }
      ],
      behavior_tree: mirda_behavior(),
      abilities: [
        %{ability_id: "cosmic-ray", cooldown: 3000, damage: 800},
        %{ability_id: "star-field", cooldown: 15000, damage: 500, aoe: true, duration: 10000},
        %{ability_id: "gravity-well", cooldown: 20000, damage: 600, pull: true},
        %{ability_id: "constellation-summon", cooldown: 30000, count: 5},
        %{ability_id: "black-hole", cooldown: 45000, damage: 1500, aoe: true},
        %{ability_id: "time-dilation", cooldown: 60000, duration: 8000},
        %{ability_id: "cosmic-annihilation", cooldown: 90000, damage: 3000, aoe: true}
      ],
      loot_table: [
        %{item_id: "cosmic-essence", chance: 100, quantity: 50},
        %{item_id: "mirda-blessing", chance: 50},
        %{item_id: "cosmic-legendary-gear", chance: 30},
        %{item_id: "evolution-unlock-token", chance: 10}
      ],
      respawn_time: 86_400_000,
      zone_id: "cosmic-sanctum"
    }
  end

  defp mirda_behavior do
    %BehaviorNode{
      type: :selector,
      children: [
        # Phase 4: Cosmic Annihilation
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 25}, {:ability_ready, "cosmic-annihilation"}]},
          action: {:use_ability, "cosmic-annihilation"},
          priority: 1
        },
        # Black hole in phase 3+
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 50}, {:ability_ready, "black-hole"}]},
          action: {:use_ability, "black-hole"},
          priority: 2
        },
        # Summon constellations
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "constellation-summon"},
          action: {:use_ability, "constellation-summon"},
          priority: 3
        },
        # Gravity well to pull scattered players
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "gravity-well"},
          action: {:use_ability, "gravity-well"},
          priority: 4
        },
        # Cosmic ray
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "cosmic-ray"},
          action: {:use_ability, "cosmic-ray"},
          priority: 5
        },
        # Teleport if players too close
        %BehaviorNode{
          type: :sequence,
          condition: {:target_in_range, 3},
          action: {:teleport_away},
          priority: 6
        },
        # Float and observe
        %BehaviorNode{
          type: :action,
          action: {:hover_mode},
          priority: 7
        }
      ]
    }
  end

  @doc """
  Golden Mirda - OMEGA SUPREME boss
  """
  def golden_mirda_omega do
    %__MODULE__{
      boss_id: "golden-mirda-omega",
      name: "Golden Mirda, The Eternal Supreme",
      tier: 10,
      category: "omega-boss",
      base_stats: %{
        max_health: 10_000_000,
        attack_power: 5000,
        defense: 2000,
        move_speed: 15,
        resistances: %{
          "physical" => 80,
          "fire" => 80,
          "water" => 80,
          "earth" => 80,
          "cosmic" => 95,
          "void" => 70
        }
      },
      phases: [
        %Phase{
          phase_number: 1,
          hp_threshold: 100,
          enrage: false,
          new_abilities: ["golden-judgment", "divine-cascade"],
          modifier: %{}
        },
        %Phase{
          phase_number: 2,
          hp_threshold: 80,
          enrage: false,
          new_abilities: ["reality-fracture"],
          modifier: %{attack_power_multiplier: 1.5}
        },
        %Phase{
          phase_number: 3,
          hp_threshold: 60,
          enrage: false,
          new_abilities: ["dimension-collapse"],
          modifier: %{attack_power_multiplier: 2.0}
        },
        %Phase{
          phase_number: 4,
          hp_threshold: 40,
          enrage: true,
          new_abilities: ["omega-annihilation"],
          modifier: %{attack_power_multiplier: 3.0, defense_multiplier: 1.5}
        },
        %Phase{
          phase_number: 5,
          hp_threshold: 20,
          enrage: true,
          new_abilities: ["eternal-apocalypse"],
          modifier: %{attack_power_multiplier: 5.0, defense_multiplier: 2.0, move_speed_multiplier: 2.0}
        }
      ],
      behavior_tree: golden_mirda_behavior(),
      abilities: [
        %{ability_id: "golden-judgment", cooldown: 2000, damage: 3000},
        %{ability_id: "divine-cascade", cooldown: 8000, damage: 2000, count: 10},
        %{ability_id: "reality-fracture", cooldown: 15000, damage: 5000, aoe: true},
        %{ability_id: "dimension-collapse", cooldown: 25000, damage: 8000, aoe: true},
        %{ability_id: "omega-annihilation", cooldown: 45000, damage: 15000, aoe: true},
        %{ability_id: "eternal-apocalypse", cooldown: 120000, damage: 50000, aoe: true},
        %{ability_id: "divine-shield", cooldown: 60000, duration: 10000},
        %{ability_id: "time-reversal", cooldown: 180000}
      ],
      loot_table: [
        %{item_id: "golden-essence", chance: 100, quantity: 1000},
        %{item_id: "omega-token", chance: 100},
        %{item_id: "mythic-gear-set", chance: 50},
        %{item_id: "golden-evolution-unlock", chance: 25},
        %{item_id: "title-godslayer", chance: 100}
      ],
      respawn_time: 604_800_000,
      zone_id: "golden-realm"
    }
  end

  defp golden_mirda_behavior do
    # Extremely complex multi-phase behavior
    %BehaviorNode{
      type: :selector,
      children: [
        # Eternal Apocalypse at 20%
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 20}, {:ability_ready, "eternal-apocalypse"}]},
          action: {:use_ability, "eternal-apocalypse"},
          priority: 1
        },
        # Time reversal if near death
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 10}, {:ability_ready, "time-reversal"}]},
          action: {:use_ability, "time-reversal"},
          priority: 2
        },
        # Omega annihilation at 40%
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:hp_below, 40}, {:ability_ready, "omega-annihilation"}]},
          action: {:use_ability, "omega-annihilation"},
          priority: 3
        },
        # Dimension collapse
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "dimension-collapse"},
          action: {:use_ability, "dimension-collapse"},
          priority: 4
        },
        # Divine shield when taking heavy damage
        %BehaviorNode{
          type: :sequence,
          condition: {:and, [{:damage_taken_last_5s, 100000}, {:ability_ready, "divine-shield"}]},
          action: {:use_ability, "divine-shield"},
          priority: 5
        },
        # Reality fracture
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "reality-fracture"},
          action: {:use_ability, "reality-fracture"},
          priority: 6
        },
        # Divine cascade
        %BehaviorNode{
          type: :sequence,
          condition: {:ability_ready, "divine-cascade"},
          action: {:use_ability, "divine-cascade"},
          priority: 7
        },
        # Golden judgment
        %BehaviorNode{
          type: :action,
          action: {:use_ability, "golden-judgment"},
          priority: 8
        }
      ]
    }
  end

  # Stub definitions for other bosses
  def tide_colossus, do: %__MODULE__{boss_id: "tide-colossus", name: "Tide Colossus", tier: 6}
  def gold_hoarder_dragon, do: %__MODULE__{boss_id: "gold-hoarder-dragon", name: "Gold Hoarder Dragon", tier: 7}
  def diamond_sentinel, do: %__MODULE__{boss_id: "diamond-sentinel", name: "Diamond Sentinel", tier: 7}
  def star_weaver, do: %__MODULE__{boss_id: "star-weaver", name: "Star Weaver", tier: 7}
  def shadow_court_archon, do: %__MODULE__{boss_id: "shadow-court-archon", name: "Shadow Court Archon", tier: 7}
  def void_titan, do: %__MODULE__{boss_id: "void-titan", name: "Void Titan", tier: 8}
  def demon_king_xaroth, do: %__MODULE__{boss_id: "demon-king-xaroth", name: "Demon King Xaroth", tier: 8}
  def ai_nexus_prime, do: %__MODULE__{boss_id: "ai-nexus-prime", name: "AI Nexus Prime", tier: 8}
  def titanborne_emperor, do: %__MODULE__{boss_id: "titanborne-emperor", name: "Titanborne Emperor", tier: 8}

  @doc """
  Get boss by ID
  """
  def get_boss(boss_id) do
    Enum.find(all_bosses(), fn boss -> boss.boss_id == boss_id end)
  end
end
