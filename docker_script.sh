#!/bin/bash
set -ex
#image=hub.byted.org/base/lab.cuda.devel:12.8.0
#image=hub.byted.org/base/lagrange.torch27.cuda:445dc28b42fefc7bd62c92a5fd38abfc
#image=hub.byted.org/base/jaguar2_runtime_cuda_12.4.1_tf_2.15:1.5.0.8
image=hub.byted.org/base/ubuntu2404.python312.torch212.cu130:latest

docker run -itd \
    --name $1 \
    -v /data00:/data00 \
    -v /data01:/data01 \
    -v /data02:/data02 \
    -v /data03:/data03 \
    -v /data00/tiger/cpp_tools:/opt/tiger/cpp_tools \
    -v /data00/tiger/pyutil:/opt/tiger/pyutil \
    -v /data00/tiger/ss_lib:/opt/tiger/ss_lib \
    -v /data00/tiger/ss_conf:/opt/tiger/ss_conf \
    -v /data00/tmp/consul_agent:/opt/tmp/consul_agent \
    -v /data00/tiger/consul_deploy:/opt/tiger/consul_deploy \
    -v /data00/tiger/yarn_deploy:/opt/tiger/yarn_deploy \
    -v /data00/tiger/typhoon-blade:/opt/tiger/typhoon-blade \
    -v /data00/tiger/jdk:/opt/tiger/jdk \
    -v /dev/shm:/dev/shm \
    -v //home/wangxu.oao/code:/code \
    --runtime=nvidia \
    --network host \
    --privileged \
    $image \
    /bin/bash
