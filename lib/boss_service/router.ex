defmodule BossService.Router do
  @moduledoc """
  HTTP Router for Boss Service
  """
  use Plug.Router
  alias BossService.{BossRegistry, InstanceManager, BossInstance}

  plug(Plug.Logger)
  plug(:match)
  plug(Plug.Parsers, parsers: [:json], json_decoder: Jason)
  plug(:dispatch)

  # Health check
  get "/health" do
    send_json(conn, 200, %{
      status: "healthy",
      service: "boss-service",
      version: "0.1.0"
    })
  end

  # Get all boss definitions
  get "/bosses" do
    bosses = BossRegistry.get_all_bosses()

    # Return simplified view without full behavior trees
    simplified =
      Enum.map(bosses, fn boss ->
        %{
          boss_id: boss.boss_id,
          name: boss.name,
          tier: boss.tier,
          category: boss.category,
          base_stats: boss.base_stats,
          abilities: length(boss.abilities),
          phases: length(boss.phases)
        }
      end)

    send_json(conn, 200, simplified)
  end

  # Get specific boss definition
  get "/bosses/:boss_id" do
    case BossRegistry.get_boss(boss_id) do
      nil ->
        send_json(conn, 404, %{error: "Boss not found"})

      boss ->
        # Return full definition including behavior tree
        send_json(conn, 200, boss)
    end
  end

  # Get all active boss instances
  get "/instances" do
    instances = InstanceManager.list_instances()
    send_json(conn, 200, instances)
  end

  # Spawn a new boss instance
  post "/instances/spawn" do
    case conn.body_params do
      %{"boss_id" => boss_id} ->
        position = Map.get(conn.body_params, "position", %{x: 0, y: 0, z: 0})

        case InstanceManager.spawn_boss(boss_id, position) do
          {:ok, instance_id} ->
            send_json(conn, 201, %{
              instance_id: instance_id,
              boss_id: boss_id,
              position: position
            })

          {:error, reason} ->
            send_json(conn, 400, %{error: inspect(reason)})
        end

      _ ->
        send_json(conn, 400, %{error: "Missing boss_id"})
    end
  end

  # Get boss instance state
  get "/instances/:instance_id" do
    case BossInstance.get_state(instance_id) do
      {:ok, state} ->
        send_json(conn, 200, state)

      {:error, reason} ->
        send_json(conn, 404, %{error: inspect(reason)})
    end
  end

  # Apply damage to boss instance
  post "/instances/:instance_id/damage" do
    case conn.body_params do
      %{"amount" => amount, "attacker_id" => attacker_id} when is_number(amount) ->
        case BossInstance.take_damage(instance_id, amount, attacker_id) do
          {:ok, result} ->
            send_json(conn, 200, result)

          {:error, reason} ->
            send_json(conn, 400, %{error: inspect(reason)})
        end

      _ ->
        send_json(conn, 400, %{error: "Invalid request body"})
    end
  end

  # Force boss to use ability (for testing)
  post "/instances/:instance_id/ability" do
    case conn.body_params do
      %{"ability_id" => ability_id} ->
        BossInstance.use_ability(instance_id, ability_id)
        send_json(conn, 200, %{status: "ability queued"})

      _ ->
        send_json(conn, 400, %{error: "Missing ability_id"})
    end
  end

  # Set boss target
  post "/instances/:instance_id/target" do
    case conn.body_params do
      %{"target_id" => target_id} ->
        BossInstance.set_target(instance_id, target_id)
        send_json(conn, 200, %{status: "target set"})

      _ ->
        send_json(conn, 400, %{error: "Missing target_id"})
    end
  end

  # Despawn boss instance
  delete "/instances/:instance_id" do
    case InstanceManager.despawn_boss(instance_id) do
      :ok ->
        send_json(conn, 200, %{status: "despawned"})

      {:error, reason} ->
        send_json(conn, 404, %{error: inspect(reason)})
    end
  end

  # Fallback
  match _ do
    send_json(conn, 404, %{error: "Not found"})
  end

  # Helpers

  defp send_json(conn, status, data) do
    conn
    |> put_resp_content_type("application/json")
    |> send_resp(status, Jason.encode!(data))
  end
end
