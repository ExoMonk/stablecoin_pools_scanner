## Stablecoin Pools Scanner

Scan for stablecoin pools on Ethereum and EVM chains.

Core Functionality:

- Pool Registration: registerPool() to add new pools for monitoring
- Pool Scanning: scanPool() and scanAllPools() for individual and batch scanning
- Pool Management: Status updates, configuration management, and emergency detection
- Data Retrieval: Multiple view functions to get pool information and metrics

## Usage

### Build

```shell
$ forge build
```

### Test

```shell
$ forge test
```

### Format

```shell
$ forge fmt
```

### Deploy

```shell
$ forge script script/Counter.s.sol:CounterScript --rpc-url <your_rpc_url> --private-key <your_private_key>
```
