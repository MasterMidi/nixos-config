# .NET 8 Source Link in Git worktrees

If the .NET 8 SDK's `Microsoft.Build.Tasks.Git` fails with `Unsupported repository extension 'relativeworktrees'`, run the local build with `/p:EnableSourceControlManagerQueries=false`. This disables source-control metadata discovery for that invocation without changing repository configuration or project files. Use the SDK required by `global.json`.
