# azure-terraform-bootstrap

The foundation for every Azure project. In each environment a project belongs to, CI creates:

- a resource group
- a container for its Terraform state
- a plan and a deploy identity for its GitHub Actions workflows

| Path                           | Contains                                                                                        | Run by                    |
|--------------------------------|-------------------------------------------------------------------------------------------------|---------------------------|
| `foundation/`                  | What GitHub Actions needs before it can run: the state storage and this repository's own logins | **You**, from your laptop |
| `bootstrap/`                   | The list of projects and what each one gets                                                     | GitHub Actions            |
| `modules/github_actions_oidc/` | Plan and deploy identities for one project in one environment                                   | Used by both              |

| Related repository       | Contains                                                           |
|--------------------------|--------------------------------------------------------------------|
| `azure-terraform-shared` | Resources used by several projects, such as the container registry |
| `github-workflows`       | Reusable GitHub Actions workflows                                  |
| `azure-terraform-labels` | Standard tags                                                      |

> **This repository's deploy identity effectively controls the subscription.** Merging to `main` deploys straight away,
> so keep `main` protected, read the plan before you merge, and be careful who gets write access.

## Environments

An environment is one Azure subscription, in any tenant. Each has its own state storage and identities, so nothing in
one can reach another. The same name is used everywhere. For `prod`:

| Where              | Name            | Used for                       |
|--------------------|-----------------|--------------------------------|
| `variables.tf`     | `prod`, `prd1`  | Default environment and suffix |
| `backend` block    | `sttfstateprd1` | Where the state is             |
| GitHub environment | `prod`          | Deployments. Only from `main`  |

`prod` is the only environment, so it's the default everywhere and the commands need no extra options.

## First-time setup

You need to be Owner of the subscription, and Global Administrator or Privileged Role Administrator in Entra.

### 1. Create the foundation

`foundation/` creates the storage account that its own state belongs in. That storage doesn't exist yet, so the first
run keeps the state in a file on your laptop.

You don't need Terraform workspaces: each environment already has its own storage account. Stay on the `default` one.

```sh
az login
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)

cd foundation

printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf

terraform init -reconfigure
terraform apply
```

### 2. Move its state to Azure

The storage exists now. This copies the state file into it, and doesn't touch any resources. Answer `yes` when asked. If
you get a 403, wait a few minutes and try again: your access to the storage is new.

```sh
rm backend_override.tf
terraform init -migrate-state
terraform plan              # should show no changes
rm -rf terraform.tfstate*   # only after that plan shows no changes
```

### 3. Connect GitHub

Run `terraform output github_secrets`, then
[set up this repository on GitHub](#setting-up-a-repository-on-github).

### 4. Let GitHub Actions take over

Open a pull request, check the plan, then merge. Merging deploys it.

## Changing the foundation

For example after adding an Azure service. GitHub Actions never runs this folder, so apply it yourself:

```sh
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
cd foundation
terraform init
terraform apply
```

## Setting up the GitHub organization

This is already done for `tech4life-labs`, and applies to every repository in it, including new ones:

- **Secrets:** `AZURE_SUBSCRIPTION_ID` and `AZURE_TENANT_ID`, visible to all repositories.
- **Rulesets:** `org-protect-main` only allows changes to `main` through a pull request with signed commits.
  `org-protect-versions` stops `v*` tags from being changed or deleted.
- **Runners:** under Settings > Actions > Runner groups > Default, public repositories are allowed. Otherwise their jobs
  can stay queued. Never add your own machine to this group: strangers' pull requests could run code on it.
- **Two-factor authentication** is required.

## Setting up a repository on GitHub

Do this once for this repository and for each project's repository, **before merging its first pull request**.

1. Under Settings > Environments, create `prod` and limit its deployments to the `main` branch. Without this rule, any
   branch could deploy.
2. Add these secrets. The others come from the organization:

   | Secret            | Where              | Value                                           |
   |-------------------|--------------------|-------------------------------------------------|
   | `AZURE_CLIENT_ID` | Repository         | Client ID of `appreg-gha-<project>-prod-plan`   |
   | `AZURE_CLIENT_ID` | `prod` environment | Client ID of `appreg-gha-<project>-prod-deploy` |

   It's there twice on purpose. Jobs in `prod` get the deploy login, everything else gets the plan login.

   To list a project's client IDs, for example for `shared`:
   ```sh
   az ad app list --filter "startswith(displayName,'appreg-gha-shared-')" --query "[].{name:displayName, clientId:appId}" -o table
   ```
3. After the first pull request has run, add a ruleset for the default branch that requires its status checks,
   `validate / Validate` and `plan / Plan`, and branches to be up to date. The organization already does the rest.

## Adding a project

1. Create its repository in the organization, **with a README**, because you can't push straight to `main`. Then use
   `git clone`.
2. Add an entry to `all_projects` in `bootstrap/locals.tf`. `owner` and `owner_id` are the same for every project. Get
   the `id`, and check that the subject uses it, with:
   ```sh
   gh api repos/tech4life-labs/REPO --jq .id
   gh api repos/tech4life-labs/REPO/actions/oidc/customization/sub   # use_immutable_subject should be true
   ```
3. Set its `location`, such as `eastus`. Changing it later deletes the project's resource group **and everything in
   it**, and creates it again.
4. If it uses an Azure service that no project has used yet, add it to the list in `foundation/providers.tf` and
   [apply the foundation](#changing-the-foundation). For example, Cosmos DB needs `Microsoft.DocumentDB`.
5. Open a pull request, check the plan, then merge.
6. Do steps 1 and 2 of [setting up its repository](#setting-up-a-repository-on-github).
7. In the project's repository, copy the workflows, `variables.tf` and the backend block from `azure-terraform-shared`,
   and set `container_name` to the project's name. Push them on a branch and open a pull request.
8. Do step 3 of setting up its repository, then merge.

## Adding an environment

For example `staging`, in its own subscription or tenant:

1. Allow `staging` in `azure-terraform-labels`, release it, and update the `ref` in this repository and the projects.
2. Give each environment its own files in `bootstrap/envs/`. For example `staging.backend.hcl`:
   ```hcl
   storage_account_name = "sttfstatestg1"
   ```
   and `staging.tfvars`:
   ```hcl
   environment = "staging"
   name_suffix = "stg1"
   ```
   Do the same for `prod`, with its current values. CI picks the right files by itself.
3. Make staging the default, so that forgetting an option never touches prod. Change `storage_account_name` in
   `versions.tf`, and the defaults in `variables.tf`, in both `foundation/` and `bootstrap/`. From then on, prod needs:
   ```sh
   terraform init -reconfigure -backend-config=envs/prod.backend.hcl
   terraform plan -var-file=envs/prod.tfvars
   ```
   Always use `-reconfigure` to switch. `-migrate-state` would copy one environment's state over the other's. In
   `foundation/`, the files are in `../bootstrap/envs/`.
4. Sign in to staging's subscription, then create its foundation as in steps 1 and 2 of the first-time setup:
   ```sh
   az login --tenant TENANT_ID
   az account set --subscription SUBSCRIPTION_ID
   ```
5. Create the GitHub environment `staging`, limited to `main`, with staging's own `AZURE_CLIENT_ID`,
   `AZURE_SUBSCRIPTION_ID` and `AZURE_TENANT_ID`. These override the organization's and the repository's. Pull requests
   don't run in it, so staging's plans need their own secrets: `STAGING_AZURE_CLIENT_ID` in the repository, and
   `STAGING_AZURE_SUBSCRIPTION_ID` and `STAGING_AZURE_TENANT_ID` in the organization.
6. In `pr.yml` and `deploy.yml`, copy the `prod` job as `staging`. In `pr.yml`, pass it the `STAGING_` secrets. In
   `deploy.yml`, also add `needs: staging` to `prod` so that staging goes first.
7. Add `"staging"` to the `environments` of each project that needs it, and deploy.
8. Repeat steps 2, 3, 5 and 6 in those projects' repositories.

## Renaming or moving a repository

This changes its OIDC subject, so CI can't sign in until you update it. For a project, change `bootstrap/locals.tf`.
For this repository, change `foundation/logins.tf` and apply the foundation in each environment.

## Fixing a broken CI

If CI can't sign in, check the repository's and the organization's secrets, and
[apply the foundation](#changing-the-foundation). If that isn't enough, you can run Terraform yourself:

```sh
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
cd bootstrap
terraform init
terraform plan
```

## Destroying things

Pick the smallest one that does what you need. `terraform destroy` always shows what it will delete and asks you to type
`yes`, so read that list first.

| You want to delete                            | Do this                                         |
|-----------------------------------------------|-------------------------------------------------|
| What a project deployed, but keep the project | [Empty a project](#empty-a-project)             |
| A project completely                          | [Remove a project](#remove-a-project)           |
| Everything in an environment                  | [Delete an environment](#delete-an-environment) |

Run these from your laptop, signed in to the right subscription:

```sh
az login
az account show   # is this the right subscription?
export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
```

### Empty a project

In the project's own repository:

```sh
terraform init
terraform destroy
```

The resource group, state and logins stay, so you can deploy again at any time. The next merge to the project's `main`
does that too, and creates everything again.

### Remove a project

1. If the project uses services with soft delete, such as Key Vault, [empty it](#empty-a-project) first. Otherwise their
   names can stay reserved until they're purged.
2. Here, remove its entry from `all_projects` in `bootstrap/locals.tf`, or one environment from its `environments`.
3. Open a pull request, check the plan, then merge.

This deletes the project's resource group **and everything in it**, its state container and its logins. Only the state
container can be restored, for 30 days.

### Delete an environment

**This deletes every project in the environment and all Terraform state. It can't be undone.** Don't merge anything in
this repository until you're done, because that would create the projects again.

Go in this order. The foundation comes last, because it holds the state of everything else.

1. [Empty](#empty-a-project) the projects that use services with soft delete.

2. Destroy all projects. This includes everything in their resource groups:
   ```sh
   cd bootstrap
   terraform init
   terraform destroy
   ```

3. Move the foundation's state back to your laptop. It's stored in the storage account you're about to delete, so
   Terraform would lose it halfway. This is the first-time setup in reverse. Answer `yes` when asked:
   ```sh
   cd ../foundation
   terraform init
   printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf
   terraform init -migrate-state
   terraform state list   # should list the storage account and logins. If it's empty, stop here
   ```

4. Destroy the foundation:
   ```sh
   terraform destroy
   ```

5. Once that has succeeded, clean up the local files:
   ```sh
   rm -r backend_override.tf terraform.tfstate*
   ```

To build the environment again, start from [First-time setup](#first-time-setup). The logins get new client IDs, so
replace the `AZURE_CLIENT_ID` secrets in every repository.

If the environment is gone for good, also remove it from `environments` in `bootstrap/locals.tf`, from the workflows and
from `bootstrap/envs/` if it has files there, and delete its GitHub environments and secrets.
