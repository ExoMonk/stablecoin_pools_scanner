## Stablecoin Pools Scanner

Scan for stablecoin pools on Ethereum and EVM chains.

Core Functionality:

- Pool Registration: registerPool() to add new pools for monitoring
- Pool Scanning: scanPool() and scanAllPools() for individual and batch scanning
- Pool Management: Status updates, configuration management, and emergency detection
- Data Retrieval: Multiple view functions to get pool information and metrics

## Usage

```shell
source .env
```

### Register New Pool

Inputs Required

- Pool Address
- Pool Type
- Pool Tokens
- Pool Name

```shell
$ cast send 0x98270DA146eC2D09b71a17Eb2bEffccb70857055 \
"registerPool(address,uint8,address[],string)" \
0x3041CbD36888bECc7bbCBc0045E3B1f144466f5f \
2 \
"[0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48,0xdAC17F958D2ee523a2206206994597C13D831ec7]" \
"Uniswap V2 USDC/USDT" \
--private-key $PRIVATE_KEY \
--rpc-url http://127.0.0.1:8545
```

#### Getting Pool Information and metrics

```shell
$ ./tools/get_pool_info.bash 0x3041CbD36888bECc7bbCBc0045E3B1f144466f5f

$ ./tools/get_pool_metrics.bash 0x3041CbD36888bECc7bbCBc0045E3B1f144466f5f
```

#### Scanning Pools

- All Pools
```shell
$ cast send 0x98270DA146eC2D09b71a17Eb2bEffccb70857055 \
"scanAllPools()" \
--private-key $PRIVATE_KEY --rpc-url http://127.0.0.1:8545
```

- Specific Pool

```shell
$ cast send 0x98270DA146eC2D09b71a17Eb2bEffccb70857055 \
"scanPool(address)" \
0x3041CbD36888bECc7bbCBc0045E3B1f144466f5f \
--private-key $PRIVATE_KEY --rpc-url http://127.0.0.1:8545
```

## Test

```shell
$ forge test
```

## Deploy

```shell
$ forge script script/Counter.s.sol:CounterScript --rpc-url <your_rpc_url> --private-key <your_private_key>
```
