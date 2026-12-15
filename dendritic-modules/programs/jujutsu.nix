{ self, ... }:
{
  flake.homeModules.jujutsu =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        hunk
      ];

      programs.jujutsu = {
        enable = true;
        settings = {
          user = {
            name = "Michael Andreas Graversen";
            email = "home@michael-graversen.dk";
          };
          template-aliases."format_short_id(id)" = "id.shortest()";
          template-aliases."merge_parent_name(commit)" = ''
            try(
              commit.local_bookmarks().first().name(),
              with(commit.remote_bookmarks().first(), |ref| ref.name() ++ "@" ++ ref.remote()),
              commit.change_id().shortest(8),
            )
          '';
          templates.new_description = ''
            if(parents.len() > 1,
              "Merge " ++ parents.skip(1).map(|p| merge_parent_name(p)).join(", ")
                ++ " into " ++ merge_parent_name(parents.first()) ++ "\n",
            )
          '';
          ui = {
            pager = [
              "hunk"
              "pager"
            ];
            diff-formatter = ":git";
          };
        };
      };

      programs.jjui = {
        enable = true;
        settings = {
          preview.show_at_start = true;
          ssh.hijack_askpass = true;
          actions = [
            {
              name = "parallelize-selected";
              desc = "parallelize selected changes";
              key = "alt+p";
              scope = "revisions";
              lua = ''
                local change_ids = revisions.checked()
                if #change_ids < 2 then
                  flash({ text = "Select at least two changes", error = true })
                  return
                end

                local args = { "parallelize" }
                for _, change_id in ipairs(change_ids) do
                  table.insert(args, change_id)
                end

                local _, err = jj(args)
                if err then
                  flash({ text = err, error = true, sticky = true })
                  return
                end

                flash("Parallelized " .. #change_ids .. " changes")
                revisions.refresh({ selected_revision = change_ids[1] })
              '';
            }
          ];
        };
      };
    };

  flake.homeModules.jujutsu-hyperion =
    { lib, ... }:
    {
      imports = [ self.homeModules.jujutsu ];

      programs.jujutsu.settings.user = {
        name = lib.mkForce "Michael Andreas Graversen";
        email = lib.mkForce "mgr@solita.dk";
      };
    };
}
