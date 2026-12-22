const { ethers } = require("hardhat");

/**
 * Encrypts or decrypts data using a key to match the Solidity `encryptDecrypt` function.
 * @param {Buffer} data - The data to encrypt/decrypt (Buffer format).
 * @param {Buffer} key - The encryption/decryption key (Buffer format).
 * @returns {Buffer} - The encrypted or decrypted data as a Buffer.
 */
function encryptDecrypt(data, key) {
    const result = Buffer.alloc(data.length);

    for (let i = 0; i < data.length; i += 32) {
        const offsetBuffer = Buffer.alloc(32);
        offsetBuffer.writeUInt32BE(i, 28); // Offset for keccak256 hashing

        const offsetHash = ethers.keccak256(Buffer.concat([key, offsetBuffer]));
        const hashBytes = Buffer.from(offsetHash.slice(2), 'hex');

        for (let j = 0; j < 32 && i + j < data.length; j++) {
            result[i + j] = data[i + j] ^ hashBytes[j];
        }
    }


    // Print the result byte-by-byte in hexadecimal format
    console.log("Encrypted Data (Hex Bytes):");
    for (let i = 0; i < result.length; i++) {
        console.log(`Byte ${i}: 0x${result[i].toString(16).padStart(2, '0')}`);
    }
    return result;

}


// Example URI and key in bytes, ensuring the format matches Solidity
const uri = "https://ipfs.tesseractx.com/ipfs/QmahtAaEnTuL96Xz564Np8X7TZSdGfw818zvWUSCkJ5uhZ";
const keyString = "riddhish";

// Convert URI and key to Buffer objects
const uriBytes = Buffer.from(uri, 'utf8');
const keyBytes = Buffer.from(keyString, 'utf8');
console.log("uribytes", ethers.hexlify(uriBytes), ethers.hexlify(keyBytes))
// Encrypt the data to match Solidity results
const encryptedData = encryptDecrypt(uriBytes, keyBytes);
console.log("Encrypted Data (Hex):", ethers.hexlify(encryptedData));

// // Decrypting back to verify consistency
// const decryptedData = encryptDecrypt(encryptedData, keyBytes);
// console.log("Decrypted Data (String):", decryptedData.toString('utf8'));
