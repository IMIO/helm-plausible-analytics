# SPDX-License-Identifier: AGPL-3.0-or-later
#
# Site provisioning for the plausible-analytics Helm chart (README, "Site provisioning").
#
# Run by the provisioning Job in the Plausible image:
#   /app/bin/plausible eval 'Code.eval_file("/provisioning/provision.exs")'
# Reads PROVISIONING_CONFIG (config.json, rendered and validated by the chart). For each listed site:
# creates the site if Plausible has none with this domain, then reuses or creates its shared link.
# Writes the tokens Secret manifest to PROVISIONING_OUTPUT only when every site succeeded, so a failed
# run leaves the Secret as it was. Never deletes nor updates a site or a link.
# Calls Plausible CE's own functions (Sites, Teams), as of v3.2.2.

defmodule PlausibleProvisioning do
  import Ecto.Query

  alias Plausible.{Repo, Site, Sites, Teams}
  alias Plausible.Auth.User
  alias Plausible.Site.SharedLink

  # Exit codes: Kubernetes retries the Job after a temporary failure; its podFailurePolicy fails it at
  # once after a permanent one, that a retry cannot fix.
  @temporary 1
  @permanent 2

  def main do
    config = System.fetch_env!("PROVISIONING_CONFIG") |> File.read!() |> Jason.decode!()
    start_repo()
    ensure_migrated()

    {owner, team} = owner_and_team(config["owner"])
    sites = config["sites"]
    validate_new_sites(sites)
    dry_run = config["dryRun"]

    context = %{
      owner: owner,
      team: team || create_team(owner, dry_run),
      dry_run: dry_run,
      link_name: config["sharedLinkName"]
    }

    result =
      Enum.reduce(sites, new_result(), fn site, result -> provision(site, context, result) end)

    not_in_list = report_sites_not_in_list(sites)

    if result.errors > 0 do
      fail("#{result.errors} site(s) failed, the Secret is left as it was")
    end

    write_secret(config, result.tokens)
    report_summary(context.dry_run, result, not_in_list)
  end

  # Plausible.Release.prepare/0 is private: start what Plausible.Repo, Sites and Timex need.
  defp start_repo do
    :ok = Application.ensure_loaded(:plausible)

    for app <- [:ssl, :postgrex, :ecto, :ecto_sql, :tzdata] do
      {:ok, _} = Application.ensure_all_started(app)
    end

    {:ok, _} = Repo.start_link(pool_size: 2)
  end

  # With helm upgrade without --wait the hook can start before the new pod has migrated:
  # fail, and the Job retries.
  defp ensure_migrated do
    pending =
      for {:down, version, name} <- Ecto.Migrator.migrations(Repo), do: "#{version}_#{name}"

    if pending != [] do
      fail(
        "#{length(pending)} pending migrations (#{Enum.join(pending, ", ")}): " <>
          "Plausible has not finished migrating, the Job retries",
        @temporary
      )
    end
  end

  # Sites.create/3 without a team would use the owner's personal team that is not set up yet,
  # so the team is passed explicitly: the one the owner owns, or nil when the owner owns none yet.
  # That team is created by create_team/2 once the sites are validated, like the UI on a first site.
  defp owner_and_team(email) do
    owner =
      Repo.get_by(User, email: email) ||
        fail("owner #{email} not found: create this user in Plausible first")

    team =
      case Teams.get_by_owner(owner) do
        {:ok, team} ->
          team

        {:error, :no_team} ->
          nil

        {:error, :multiple_teams} ->
          fail("owner #{email} owns several teams: provisioning needs exactly one")
      end

    {owner, team}
  end

  defp create_team(owner, true = _dry_run) do
    IO.puts("owner #{owner.email}: team would be created")
    nil
  end

  defp create_team(owner, false = _dry_run) do
    case Teams.get_or_create(owner) do
      {:ok, team} ->
        team

      {:error, reason} ->
        fail("owner #{owner.email}: cannot create its team (#{inspect(reason)})")
    end
  end

  # Before writing anything: the sites to create must pass Plausible's own checks, and must not be
  # a domain renamed in Plausible (the domain_change_disallowed constraint would refuse the insert).
  defp validate_new_sites(sites) do
    errors =
      sites
      |> Enum.filter(&is_nil(Sites.get_by_domain(&1["domain"])))
      |> Enum.map(&new_site_error(&1["domain"], &1["timezone"]))
      |> Enum.reject(&is_nil/1)

    if errors != [] do
      Enum.each(errors, &IO.puts/1)
      fail("#{length(errors)} site(s) cannot be created, nothing was changed")
    end
  end

  defp new_site_error(domain, timezone) do
    changeset = Site.new(%{domain: domain, timezone: timezone})

    renamed_to =
      Repo.one(
        from(s in Site, where: s.domain_changed_from == ^domain, select: s.domain, limit: 1)
      )

    cond do
      not changeset.valid? -> "#{domain}: refused by Plausible: #{errors_text(changeset)}"
      renamed_to -> "#{domain}: renamed to #{renamed_to} in Plausible, list #{renamed_to} instead"
      true -> nil
    end
  end

  defp new_result,
    do: %{sites_created: 0, links_created: 0, links_reused: 0, errors: 0, tokens: %{}}

  defp provision(%{"domain" => domain, "timezone" => timezone, "key" => key}, context, result) do
    with {:ok, site, result} <- site(domain, timezone, context, result),
         {:ok, link, result} <- link(site, domain, context, result) do
      if link, do: put_in(result.tokens[key], link.slug), else: result
    else
      {:error, message} ->
        IO.puts("#{domain}: ERROR #{message}")
        %{result | errors: result.errors + 1}
    end
  end

  defp site(domain, timezone, context, result) do
    case Sites.get_by_domain(domain) do
      nil when context.dry_run ->
        IO.puts("#{domain}: site would be created")
        {:ok, nil, %{result | sites_created: result.sites_created + 1}}

      nil ->
        case Sites.create(context.owner, %{domain: domain, timezone: timezone}, context.team) do
          {:ok, %{site: site}} ->
            IO.puts("#{domain}: site created")
            {:ok, site, %{result | sites_created: result.sites_created + 1}}

          {:error, step, reason, _changes} ->
            {:error, "site not created (#{step}): #{errors_text(reason)}"}
        end

      site ->
        if is_nil(context.team) or site.team_id != context.team.id do
          IO.puts("#{domain}: site belongs to another team, used as is")
        end

        {:ok, site, result}
    end
  end

  defp link(nil, domain, _context, result) do
    IO.puts("#{domain}: link would be created")
    {:ok, nil, %{result | links_created: result.links_created + 1}}
  end

  defp link(site, domain, context, result) do
    name = String.replace(context.link_name, "{domain}", domain)

    case Repo.get_by(SharedLink, site_id: site.id, name: name) do
      %SharedLink{} = link ->
        IO.puts("#{domain}: link reused")
        warn_if_restricted(link, domain)
        {:ok, link, %{result | links_reused: result.links_reused + 1}}

      nil when context.dry_run ->
        IO.puts("#{domain}: link would be created")
        {:ok, nil, %{result | links_created: result.links_created + 1}}

      nil ->
        case Sites.create_shared_link(site, name) do
          {:ok, link} ->
            IO.puts("#{domain}: link created")
            {:ok, link, %{result | links_created: result.links_created + 1}}

          {:error, reason} ->
            {:error, "link not created: #{errors_text(reason)}"}
        end
    end
  end

  # Published anyway: the fix is in Plausible's UI, and a missing key would break the consumer instead.
  defp warn_if_restricted(link, domain) do
    if SharedLink.password_protected?(link) do
      IO.puts("#{domain}: WARNING the link is password-protected, its token needs the password")
    end

    if SharedLink.limited_to_segment?(link) do
      IO.puts("#{domain}: WARNING the link is limited to a segment")
    end
  end

  defp report_sites_not_in_list(sites) do
    listed = MapSet.new(sites, & &1["domain"])

    not_in_list =
      Repo.all(from(s in Site.regular(), select: s.domain, order_by: s.domain))
      |> Enum.reject(&MapSet.member?(listed, &1))

    Enum.each(not_in_list, &IO.puts("#{&1}: not in the list"))
    length(not_in_list)
  end

  # data, not stringData: server-side apply tracks each data key, so a key no longer sent
  # (a site removed from the list) leaves the Secret.
  defp write_secret(config, tokens) do
    secret = %{
      "apiVersion" => "v1",
      "kind" => "Secret",
      "metadata" => %{"name" => config["secretName"], "labels" => config["secretLabels"]},
      "type" => "Opaque",
      "data" => Map.new(tokens, fn {key, slug} -> {key, Base.encode64(slug)} end)
    }

    File.write!(System.fetch_env!("PROVISIONING_OUTPUT"), Jason.encode!(secret))
  end

  defp report_summary(dry_run, result, not_in_list) do
    if dry_run do
      IO.puts(
        "provisioning dry run: #{result.sites_created} sites would be created, " <>
          "#{result.links_created} links would be created, #{result.links_reused} links reused, " <>
          "#{not_in_list} sites not in the list"
      )
    else
      IO.puts(
        "provisioning done: #{result.sites_created} sites created, " <>
          "#{result.links_created} links created, #{result.links_reused} links reused, " <>
          "#{not_in_list} sites not in the list"
      )
    end
  end

  defp errors_text(%Ecto.Changeset{errors: errors}) do
    Enum.map_join(errors, ", ", fn {field, {message, _}} -> "#{field} #{message}" end)
  end

  defp errors_text(reason), do: inspect(reason)

  defp fail(message, exit_code \\ @permanent) do
    IO.puts("provisioning failed: #{message}")
    System.halt(exit_code)
  end
end

PlausibleProvisioning.main()
