# linux-setup

All setup scripts for  local Ci/CD system

  * base
    * base-setup.sh - this script sets up the core Debian 13 (Trixie) system. (ssh)
  * resources
    * docker-convience.sh - script provided by docker to setup docker engine etc...
    * instalk3.sh - script provided by kubernetes (k3) lightweight
  * zoox-ci
    * zoox-ci.sh - script that will setup the ci server. (Gitea, Postgresql)
  * zoox-stage
    * zoox-stage.sh - script to setup the staging server. (Neo4j)
  * zoox-prod
    * zoox-prod.sh - script to setup the simulated production system. ()
