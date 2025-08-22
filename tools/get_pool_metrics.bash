#!/bin/bash

if [ $# -eq 0 ]; then
    echo "Usage: $0 <pool_address>"
    exit 1
fi

POOL_ADDRESS_INPUT=$1

decode_pool_metrics() {
    local pool_address=$1
    local contract_address="0x98270DA146eC2D09b71a17Eb2bEffccb70857055"
    local rpc_url="http://127.0.0.1:8545"
    
    # Get raw output
    local raw_output=$(cast call $contract_address \
        "getPoolMetrics(address)" \
        $pool_address \
        --rpc-url $rpc_url)

    # Decode (6 fields: volume24h, fees24h, apy, tvl, utilizationRate, lastScanBlock)
    cast abi-decode "getPoolMetrics(address)(uint256,uint256,uint256,uint256,uint256,uint256)" $raw_output
}

decode_pool_metrics $POOL_ADDRESS_INPUT
