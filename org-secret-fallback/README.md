# Deleting a repo's static keys does not stop the workflows you forgot to move

You move a repository's deploys from long-lived cloud keys to OIDC. You update the deploy workflow, prove it, and delete the repository secrets `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`. You expect any workflow you missed to fail loudly on its next run, and you plan to fix whatever goes red.

Nothing goes red.

## The trap

GitHub resolves `secrets.NAME` from the narrowest level that has it. In the documentation's words: "If a secret with the same name exists at multiple levels, the secret at the lowest level takes precedence" ([Secrets reference](https://docs.github.com/en/actions/reference/security/secrets)). Environment beats repository, repository beats organization.

So when you delete the repository secret, a workflow that still says `secrets.AWS_ACCESS_KEY_ID` does not lose its value. It quietly gets the **organization** secret of the same name, if the organization has one that is shared with that repository. The workflow you forgot keeps running, now on whatever key the organization secret holds. That is often an older and broader key than the one you just retired.

If no level has the name, the expression is still not an error. It is an empty string, and the step fails later, inside whatever tool received the blank.

Three places hide a workflow you did not move:

- **Other branches.** A staging or release branch carries its own copy of `.github/workflows/`. Fixing the default branch fixes nothing there.
- **Workflows that have not run since.** A scheduled job or a dispatch-only workflow shows its last green run until the next time it fires.
- **Reusable workflows.** A caller that passes `secrets: inherit` hands the called workflow "all secrets the calling workflow has access to, namely organization, repository, and environment secrets" ([workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)), so the reference may live in another repository.

In our case one migration moved two of a repository's five workflows. A third ran on schedule the next morning, resolved the organization secret, and failed on its first cloud call only because that organization key happened to be inactive already. With a live key it would have kept working, on a credential we believed that repository no longer used.

## The method

Run these before you delete anything.

1. **See what the repository would fall back to.** Names only, no values:

   ```sh
   gh api repos/OWNER/REPO/actions/organization-secrets --jq '.secrets[].name'
   ```

2. **List every reference, on every branch.** Inside a clone, after `git fetch --all --prune`:

   ```sh
   ./find_secret_refs.sh AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY
   # origin/main     .github/workflows/deploy.yml:31:          aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
   # origin/staging  .github/workflows/nightly-export.yml:18:  AWS_SECRET_ACCESS_KEY: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
   # origin/staging  .github/workflows/call-build.yml:12:      secrets: inherit   <- passes every secret to the called workflow
   ```

   It exits 1 while any reference is left and 0 when there is none, so it can gate the delete.

3. **Move them all, per branch, then delete.** One pull request per branch that deploys. Delete the repository secrets only when the script prints nothing.

4. **Close the fallback.** If the organization secret is only a leftover, take the repository off its access list, or delete it. Then a reference you still missed fails on the day it runs, which is what you wanted in the first place.

5. **Read the next real run.** The proof that a scheduled workflow is fixed is its next scheduled run, not a count of failures since some date: that count keeps showing the old failure after the fix.

## Why the usual advice misses it

Migration guides end with "remove the old secrets". They assume the removal is the test. With an organization secret of the same name underneath, the removal tests nothing, and the default-branch view of your workflows hides the other copies.
