#!/bin/bash

if [ $# -eq 0 ]; then
    echo "Usage: $0 <pool_address>"
    exit 1
fi

POOL_ADDRESS_INPUT=$1

decode_pool_info() {
    local pool_address=$1
    local contract_address="0x98270DA146eC2D09b71a17Eb2bEffccb70857055"
    local rpc_url="http://127.0.0.1:8545"
    
    # Get raw output
    local raw_output=$(cast call $contract_address \
        "getPoolInfo(address)" \
        $pool_address \
        --rpc-url $rpc_url)
    
    # Strip wrapper bytes (first 128 hex chars after 0x)
    local stripped_output="0x${raw_output:66}"
    
    # Decode
    cast abi-decode "getPoolInfo(address)(address,uint8,address[],uint256[],uint256,uint256,string,bool)" $stripped_output
}

decode_pool_info $POOL_ADDRESS_INPUT
