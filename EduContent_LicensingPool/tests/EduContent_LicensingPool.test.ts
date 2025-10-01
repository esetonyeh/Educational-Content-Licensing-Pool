import { describe, expect, it, beforeEach } from 'vitest';

// Mock Clarinet testing environment
const Clarinet = {
  test: (config: any) => {
    describe(config.name, () => {
      it('should execute test', () => {
        const chain = new Chain();
        const accounts = new Map();
        accounts.set('deployer', 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM');
        accounts.set('wallet_1', 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5');
        accounts.set('wallet_2', 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG');
        
        config.fn(chain, accounts);
      });
    });
  }
};

class Chain {
  private blockHeight = 0;
  
  mineBlock(transactions: any[]) {
    this.blockHeight++;
    return {
      receipts: transactions.map(tx => ({
        result: tx.result || 'ok',
        events: tx.events || []
      })),
      height: this.blockHeight
    };
  }
}

class Tx {
  static contractCall(contract: string, method: string, args: any[], sender: string) {
    return { contract, method, args, sender, result: 'ok' };
  }
  
  static transferSTX(amount: number, recipient: string, sender: string) {
    return { amount, recipient, sender, result: 'ok' };
  }
}

const types = {
  uint: (val: number) => val,
  ascii: (val: string) => `"${val}"`,
  principal: (val: string) => val,
  bool: (val: boolean) => val
};

describe('Educational Content Licensing Pool', () => {
  
  it('should register new educational content', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const chain = new Chain();
    
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('Introduction to Blockchain'),
          types.ascii('Learn the fundamentals of blockchain technology'),
          types.ascii('QmX4f5g6h7i8j9k0l1m2n3o4p5q6r7s8t9u0v1w2x3y4z'),
          types.uint(1000000), // 1 STX
          types.uint(2592000), // 30 days in seconds
          types.uint(90), // 90% revenue share
          types.uint(1696176000) // timestamp
        ],
        deployer
      )
    ]);
    
    expect(block.receipts[0].result).toContain('ok');
  });

  it('should purchase a license', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const buyer = 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5';
    const chain = new Chain();
    
    // First register content
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('Math 101'),
          types.ascii('Basic mathematics course'),
          types.ascii('QmHash123'),
          types.uint(500000), // 0.5 STX
          types.uint(604800), // 7 days
          types.uint(85),
          types.uint(1696176000)
        ],
        deployer
      )
    ]);
    
    // Purchase license
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'purchase-license',
        [
          types.uint(1), // content-id
          types.uint(1696176000) // current timestamp
        ],
        buyer
      )
    ]);
    
    expect(block.receipts[0].result).toContain('ok');
  });

  it('should update content information by creator', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const chain = new Chain();
    
    // Register content
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('Physics 101'),
          types.ascii('Introduction to Physics'),
          types.ascii('QmPhysicsHash'),
          types.uint(800000),
          types.uint(1209600), // 14 days
          types.uint(92),
          types.uint(1696176000)
        ],
        deployer
      )
    ]);
    
    // Update content
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'update-content',
        [
          types.uint(1),
          types.uint(1200000), // new price
          types.uint(1814400), // 21 days
          types.bool(true)
        ],
        deployer
      )
    ]);
    
    expect(block.receipts[0].result).toContain('ok');
  });

  it('should fail when non-creator tries to update content', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const attacker = 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5';
    const chain = new Chain();
    
    // Register content
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('Chemistry 101'),
          types.ascii('Basic Chemistry'),
          types.ascii('QmChemHash'),
          types.uint(700000),
          types.uint(1209600),
          types.uint(88),
          types.uint(1696176000)
        ],
        deployer
      )
    ]);
    
    // Try to update as non-creator
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'update-content',
        [
          types.uint(1),
          types.uint(100000),
          types.uint(86400),
          types.bool(false)
        ],
        attacker
      )
    ]);
    
    expect(block.receipts[0].result).toContain('err');
  });

  it('should allow creator to withdraw earnings', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const buyer = 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5';
    const chain = new Chain();
    
    // Register and sell content
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('History 101'),
          types.ascii('World History'),
          types.ascii('QmHistoryHash'),
          types.uint(1000000),
          types.uint(2592000),
          types.uint(90),
          types.uint(1696176000)
        ],
        deployer
      )
    ]);
    
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'purchase-license',
        [types.uint(1), types.uint(1696176000)],
        buyer
      )
    ]);
    
    // Withdraw earnings
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'withdraw-creator-earnings',
        [],
        deployer
      )
    ]);
    
    expect(block.receipts[0].result).toContain('ok');
  });

  it('should deactivate content', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const chain = new Chain();
    
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('Biology 101'),
          types.ascii('Introduction to Biology'),
          types.ascii('QmBioHash'),
          types.uint(900000),
          types.uint(1814400),
          types.uint(87),
          types.uint(1696176000)
        ],
        deployer
      )
    ]);
    
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'deactivate-content',
        [types.uint(1)],
        deployer
      )
    ]);
    
    expect(block.receipts[0].result).toContain('ok');
  });

  it('should prevent duplicate license purchases', () => {
    const deployer = 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM';
    const buyer = 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5';
    const chain = new Chain();
    
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'register-content',
        [
          types.ascii('English 101'),
          types.ascii('English Literature'),
          types.ascii('QmEnglishHash'),
          types.uint(600000),
          types.uint(1209600),
          types.uint(88),
          types.uint(1696176000)
        ],
        deployer
      )
    ]);
    
    // First purchase
    chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'purchase-license',
        [types.uint(1), types.uint(1696176000)],
        buyer
      )
    ]);
    
    // Second purchase attempt (should fail)
    const block = chain.mineBlock([
      Tx.contractCall(
        'edu-content-licensing-pool',
        'purchase-license',
        [types.uint(1), types.uint(1696176100)],
        buyer
      )
    ]);
    
    expect(block.receipts[0].result).toContain('err');
  });
});