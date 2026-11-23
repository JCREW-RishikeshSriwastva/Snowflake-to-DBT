# Welcome to your new dbt project!

## Contents

_This is a living document, please submit PRs improve_

- [Getting Started](#getting-started) -:- [Prerequisites](#prerequisites) | [STRTA](#scripts-to-rule-them-all)
- [Usage](#usage) -:- [Testing Locally](#testing-locally) | [Deployment Notes](#deployment-notes)
- [Contributing](#contributing) -:- [Quickstart](#quickstart) | [Guidelines](#guidelines) | [KISS](#kiss)
- External Links
  - [Architectural diagram](https://confluence.jcrew.com/display/DE/DBT+Guide)

## Getting Started

### Prerequisites

| Item          | Version | Notes    |
| ------------- | ------- | -------- |
| Python3       | see `.python-version` (local) | GitHub Actions use `.github/python-version` instead. |
| dbt-core      | >= 1.0  | >= 1.7.0 |
| dbt-snowflake | >= 1.0  | >= 1.7.0 |

For details on on how to install python on windows see [this article](https://docs.python-guide.org/starting/install3/win/). Otherwise if
using a mac make sure to have [homebrew](https://brew.sh/). In either OS once python is installed follow the quicstart inscructions below.

### Scripts-to-Rule-Them-All (STRATA)

_Note: Scripts have been built on a Mac and They will not work on Windows. If you are a windows user and would like to help build STRTA for
Windows please contribute_

This project was built under the [STRTA](https://github.com/github/scripts-to-rule-them-all) principles to facilitate local development. To
see the scripts available check the `script/` directory. For example, running the following command will attempt to bootstrap your
environment. Depending on the permissions you have on your machine this may fail. In this case see [Quickstart](#quickstart) for manual
steps. Additionally, you can inspect these scripts to learn more about the steps being taken to perform the provide action.

```
  script/bootstrap
```

### Code Docs

This project uses [dbt docs](https://docs.getdbt.com/reference/commands/cmd-docs) for code and data documentation and
[elementary](https://docs.elementary-data.com/oss/quickstart/quickstart-cli) for observability. As a shortcut the following command will
generate and serve the documentation locally:

```
  script/docs
  # or
  dbt docs generate && dbt docs serve
```

## Usage

### Running the Project

#### A note on how and why we break dbt convention for environments

By default DBT references a [profiles.yml file](https://docs.getdbt.com/docs/core/connect-data-platform/connection-profiles) in the users
home directory. However, in keeping with the practices of the [12-factor-app](https://12factor.net/config) it is best to keep your
configuration close to the project you are working in. Keeping the profile within the project root allows us to quickly debug the project,
as well as jumping between different projects. This also allows us to document our environment without exposing sensitive data.

As a result, systems/tools such as sqlfluff, precommit, and github actions all expect that the profiles.yml is located in the root of the
project. If this configuration is missing then these tools will fail to run. For CI the profile is stored in the
`.github/ci_profiles/profies.yml` file.

#### Database, schema, and table configuration

Within the dbt_project.yml there is a var named `database_map` which maps databases to their related schemas. This dictionary is used to
manage the JCrew naming conventions for development environments. This will need to be updated along with the project schema config in order
to successfully build the development environment.

```yml
    vars:
      # ...
      # required for jcrew database naming conventions
      # key value pair to mapping schemas to databases
      # database-name: schema-names
      database_map:
        datastore:
          - marts
          - dimensions
          - add new production schemas here
        normalized:
          - stg_shoppertrak
          - stg_reference
          - # add new staging scheams here
```

For more details see:
 - [Unassigned schema: How and Why](https://confluence.jcrew.com/x/iIAGKQ)
 - [How to configure your profile](https://confluence.jcrew.com/display/DE/How+To%3A+Configure+your+DBT+Cloud+Profile)
 - [DBT Project Guide](https://confluence.jcrew.com/display/DE/DBT+Project+Guide)

#### How to configure your environment

This project uses [dotenv](https://platform.sh/blog/we-need-to-talk-about-the-env/) to manage environment variables. The `env.sample` file
is the version controlled documentation for all the required environment variables. To apply this config to your project environment you can
copy the `env.sample` file to `.env` in the project root. Then use any of the methods below to configure your environment.

You can read the [dbt docs](https://docs.getdbt.com/reference/dbt-jinja-functions/env_var) to learn more about how to leverage environment
variables within the project. On a Mac run the following command to configure your environment variables

```
  cp env.sample .env && open .env
```

These configuration files have been ignored by version control so they are not accidentally committed.

**DO NOT CHECK IN THE .env (or profiles.yml) FILE TO GITHUB!!!**

##### Using Dotenv (.env)

The .env file contains all your environment variables. These can be loaded with your method of choice. Some options are:

| Method   | Action                                                                                             | Example                |
| -------- | -------------------------------------------------------------------------------------------------- | ---------------------- |
| Bash/Win | [install gotdotenv](https://github.com/joho/godotenv)                                              | `godotenv dbt build`   |
| Zsh      | [install dotenv plugin](https://github.com/ohmyzsh/ohmyzsh/tree/master/plugins/dotenv)             | `dbt build`            |
| Mac      | none                                                                                               | `script/env dbt build` |
| VSCode   | [install dot-env vscode](https://marketplace.visualstudio.com/items?itemName=dotenv.dotenv-vscode) | see docs               |

If you choose to use a CLI utility such as godotenv all commands should be proceeded by the godotenv command (ex. `godotenv dbt build`). If
you are using STRTA the environment is loaded for you automatically. In cases where you are running a command that is not supported by
STRTA you can use the `script/env` command similar to godotenv (ex. `scrtipt/env dbt build`). It is recommened that you install one of the
supported methods above.

### Testing Locally

```
  script/test
  # or
  script/test --select "one specific model"
  # or
  [set environment variables] dbt test
```

### Deployment Notes

Deployments (aka dbt Jobs) are orchestrated and manged by dbt cloud. To leverage existing pipelines we use dbt tags to identify groups of
models that should run as part of the job. Tags should only be applied to staging transformation models. Visit our [conflunce
docs](https://confluence.jcrew.com/x/fYDQJw) to learn more.

## Contributing

### Quickstart

Note for Win users: [path-to-project] is the fully qualified path to the project root.

| Setup Manually (mac)                        | Setup Manually (Windows)                      | STRTA Setup (Requires Sudo Privelegs) |
| ------------------------------------------- | --------------------------------------------- | ------------------------------------- |
| `git clone XXX`                             | `git clone XXX`                               | `git clone XXX`                       |
| `export DBT_PROFILES_DIR=$(pwd)`            | `set DBT_PROFILES_DIR="C:\[path-to-project]"` | `script/bootstrap`                    |
| `python3 -m venv .venv`                     | `python -m venv .venv`                        | dbt!`                                 |
| `source venv/bin/activate`                  | `.venv\Scripts\activate`                      |                                       |
| (optional) `brew bundle install`            | `python -m pip install -r requirements.txt`   |                                       |
| `python -m pip install -r requirements.txt` | `dbt init`                                    |                                       |
| `dbt init`                                  | `dbt deps`                                    |                                       |
| `dbt deps`                                  | `pre-commit install`                          |                                       |
| `pre-commit install`                        | `dbt debug`                                   |                                       |
| code!                                       |                                               |                                       |

> Tip: On Mac you can create an alias for the source command in your $HOME/.bashrc, $HOME/.zshrc, or whichever rc file your shell draws from. For
> example, you can add a command like alias dbt!='source <PATH_TO_VIRTUAL_ENV_CONFIG>/bin/activate', replacing <PATH_TO_VIRTUAL_ENV_CONFIG>
> with the path to your virtual environment configuration. On Windows continue to use `.venv\Scripts\activate`.

### Guidelines

See our [Team Confluence](https://confluence.jcrew.com/x/qgPcJw) for git Gitflow, style guides and more!

#### TL;DR

_Keep It Simple Simon_

- Keep pull request's review footprint small (800+/- lines).
- Only merge pull requests that you own unless given explicit permission.
- Squash commits on merge **with a descriptive title and message**.
- Assume best intentions when reading, and be constructive when writing PR comments.
- Prune your branches after merge. Only `main` should be persistent.

#### Commit hooks

This project uses [pre-commit](https://pre-commit.com/) to help keep our code clean and consistent. For details on what hooks we use see the
`.pre-commit-config.yaml` file. The project leverages this configuration both locally and in the CI pipeline. Please note that the dbt-cloud
IDE cannot use pre-commit natively so you will have to rely on Github Actions to validate your commits if you wish to not develop locally.

#### Linting

This project use sqlfluff for code linting. See our [sql style guide](https://confluence.jcrew.com/x/vAPcJw) for additional guidelines.
Learn about sqlfluff [here](https://sqlfluff.com/). This operation will run as part of pre-commit hooks howeer you may wish to lint/fix your
SQL manually. If that is the case run:

```
  sqlfluff fix
  #or
  sqlfluff lint
```

#### Generators

_Note: script/generate is not currently supported on windows, review the script for details on how to execute the codegen command_

To speed up coding this project offers a few custom generators to scaffold common patterns using the
[codegen](https://hub.getdbt.com/dbt-labs/codegen/latest/) package. Some of these have been adapted using the STRTA strategy. Check out
codegen docs or read `script/generate` for more commands.

#### Resources:

- Learn more about dbt [in the docs](https://docs.getdbt.com/docs/introduction)
- Check out [Discourse](https://discourse.getdbt.com/) for commonly asked questions and answers
- Join the [chat](https://community.getdbt.com/) on Slack for live discussions and support
- Find [dbt events](https://events.getdbt.com) near you
- Check out [the blog](https://blog.getdbt.com/) for the latest news on dbt's development and best practices
