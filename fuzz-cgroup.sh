#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# set -x

function CreateCgroup() {
  local name=$cgdomain/${1:?NAME}
  local pid=${2:?PID}

  # 2 vCPU for all fuzzers
  cpu=2

  # put all fuzzers under 1 sub group
  if [[ ! -d $cgdomain ]]; then
    if mkdir $cgdomain 2>/dev/null; then
      echo "+cpu +cpuset +memory" >$cgdomain/cgroup.subtree_control

      echo "$((cpu * 100000)) 100000" >$cgdomain/cpu.max
      echo "20G" >$cgdomain/memory.max
      echo "200G" >$cgdomain/memory.swap.max # stdout of the fuzzer has to be counted too b/c it goes to a tmpfs
    fi
  fi

  # fuzzer cgroup
  if ! mkdir $name; then
    echo " cannot create cgroup $name for pid $pid" 2>&1
    return 13
  fi
  echo "$pid" >$name/cgroup.procs

  echo "$((cpu * 100000)) 100000" >$name/cpu.max
  echo "10G" >$name/memory.max
}

function RemoveCgroup() {
  local name=$cgdomain/${1:?NAME}

  if [[ -d $name ]]; then
    sleep 1
    if grep -q 'populated 0' $name/cgroup.events 2>/dev/null; then
      rmdir $name
    else
      echo " cannot remove cgroup $name, procs: $(xargs <$name/cgroup.procs)"
      return 1
    fi
  fi
}

#######################################################################
#
set -euf
export PATH="/usr/sbin:/usr/bin:/sbin:/bin"
export LANG=C.utf8

if [[ "$(whoami)" != "root" ]]; then
  echo " you must be root " >&2
  exit 1
fi

cgdomain="/sys/fs/cgroup/fuzzing"

if [[ $# -eq 2 ]]; then
  pid_user=$(ps -o user= -p $2)
  if [[ $pid_user == "torproject" ]]; then
    if ! CreateCgroup $1 $2; then
      RemoveCgroup $1
      exit 1
    fi
  else
    echo " pid $2 belongs to $pid_user" >&2
    exit 1
  fi
elif [[ $# -eq 1 ]]; then
  RemoveCgroup $1
fi
