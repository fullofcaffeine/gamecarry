//! The fixed, product-neutral protocol envelope shared with the Haxe engine.

pub const HEADER_BYTES: usize = 16;
pub const MAX_FRAME_BYTES: usize = 1024 * 1024;
pub const MAX_PAYLOAD_BYTES: usize = MAX_FRAME_BYTES - HEADER_BYTES;
pub const MAJOR: u16 = 1;
pub const MAX_SEQUENCE: u32 = 0x7fff_ffff;

const MAGIC: [u8; 4] = *b"CSTR";

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
#[repr(u16)]
pub enum MessageType {
    Hello = 1,
    BindRoot = 2,
    Ready = 3,
    BindRejected = 4,
    EnumerateTree = 5,
    ReadExact = 6,
    ObservedFacts = 7,
    EffectFailed = 8,
    EffectUncertain = 9,
}

impl MessageType {
    fn from_code(code: u16) -> Option<Self> {
        match code {
            1 => Some(Self::Hello),
            2 => Some(Self::BindRoot),
            3 => Some(Self::Ready),
            4 => Some(Self::BindRejected),
            5 => Some(Self::EnumerateTree),
            6 => Some(Self::ReadExact),
            7 => Some(Self::ObservedFacts),
            8 => Some(Self::EffectFailed),
            9 => Some(Self::EffectUncertain),
            _ => None,
        }
    }
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub struct Frame {
    pub message_type: MessageType,
    pub sequence: u32,
    pub payload: Vec<u8>,
}

#[derive(Clone, Debug, Eq, PartialEq)]
pub enum ProtocolProblem {
    HeaderTruncated {
        actual_bytes: usize,
    },
    FrameTooLarge {
        actual_bytes: usize,
    },
    MagicMismatch,
    MajorUnsupported {
        actual_major: u16,
    },
    MessageTypeUnknown {
        actual_code: u16,
    },
    PayloadLengthOutOfRange,
    PayloadTruncated {
        expected_frame_bytes: usize,
        actual_bytes: usize,
    },
    TrailingBytes {
        expected_frame_bytes: usize,
        actual_bytes: usize,
    },
    OperationSequenceOutOfRange,
}

pub fn encode(
    message_type: MessageType,
    sequence: u32,
    payload: &[u8],
) -> Result<Vec<u8>, ProtocolProblem> {
    if payload.len() > MAX_PAYLOAD_BYTES {
        return Err(ProtocolProblem::PayloadLengthOutOfRange);
    }
    if sequence > MAX_SEQUENCE {
        return Err(ProtocolProblem::OperationSequenceOutOfRange);
    }

    let payload_length =
        u32::try_from(payload.len()).map_err(|_| ProtocolProblem::PayloadLengthOutOfRange)?;
    let mut result = Vec::with_capacity(HEADER_BYTES + payload.len());
    result.extend_from_slice(&MAGIC);
    result.extend_from_slice(&MAJOR.to_le_bytes());
    result.extend_from_slice(&(message_type as u16).to_le_bytes());
    result.extend_from_slice(&payload_length.to_le_bytes());
    result.extend_from_slice(&sequence.to_le_bytes());
    result.extend_from_slice(payload);
    Ok(result)
}

pub fn decode(bytes: &[u8]) -> Result<Frame, ProtocolProblem> {
    if bytes.len() < HEADER_BYTES {
        return Err(ProtocolProblem::HeaderTruncated {
            actual_bytes: bytes.len(),
        });
    }
    if bytes.len() > MAX_FRAME_BYTES {
        return Err(ProtocolProblem::FrameTooLarge {
            actual_bytes: bytes.len(),
        });
    }
    if bytes[0..4] != MAGIC {
        return Err(ProtocolProblem::MagicMismatch);
    }

    let major = u16::from_le_bytes([bytes[4], bytes[5]]);
    if major != MAJOR {
        return Err(ProtocolProblem::MajorUnsupported {
            actual_major: major,
        });
    }

    let message_code = u16::from_le_bytes([bytes[6], bytes[7]]);
    let message_type =
        MessageType::from_code(message_code).ok_or(ProtocolProblem::MessageTypeUnknown {
            actual_code: message_code,
        })?;

    let payload_length_u32 = u32::from_le_bytes([bytes[8], bytes[9], bytes[10], bytes[11]]);
    let payload_length = usize::try_from(payload_length_u32)
        .map_err(|_| ProtocolProblem::PayloadLengthOutOfRange)?;
    if payload_length > MAX_PAYLOAD_BYTES {
        return Err(ProtocolProblem::PayloadLengthOutOfRange);
    }

    let sequence = u32::from_le_bytes([bytes[12], bytes[13], bytes[14], bytes[15]]);
    if sequence > MAX_SEQUENCE {
        return Err(ProtocolProblem::OperationSequenceOutOfRange);
    }

    let expected_frame_bytes = HEADER_BYTES + payload_length;
    if bytes.len() < expected_frame_bytes {
        return Err(ProtocolProblem::PayloadTruncated {
            expected_frame_bytes,
            actual_bytes: bytes.len(),
        });
    }
    if bytes.len() > expected_frame_bytes {
        return Err(ProtocolProblem::TrailingBytes {
            expected_frame_bytes,
            actual_bytes: bytes.len(),
        });
    }

    Ok(Frame {
        message_type,
        sequence,
        payload: bytes[HEADER_BYTES..].to_vec(),
    })
}

#[cfg(test)]
mod tests {
    use super::{MessageType, ProtocolProblem, decode, encode};

    #[test]
    fn matches_the_haxe_known_answer() {
        let encoded = encode(MessageType::Hello, 0, &[0x01, 0x02]).expect("valid frame");
        assert_eq!(
            encoded,
            [
                0x43, 0x53, 0x54, 0x52, 0x01, 0x00, 0x01, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x01, 0x02,
            ]
        );
        assert_eq!(
            decode(&encoded).expect("known-answer frame"),
            super::Frame {
                message_type: MessageType::Hello,
                sequence: 0,
                payload: vec![0x01, 0x02],
            }
        );
    }

    #[test]
    fn rejects_malformed_frames_without_guessing() {
        assert_eq!(
            decode(b"CSTR"),
            Err(ProtocolProblem::HeaderTruncated { actual_bytes: 4 })
        );

        let mut unknown_type = encode(MessageType::Hello, 0, &[]).expect("valid frame");
        unknown_type[6] = 10;
        assert_eq!(
            decode(&unknown_type),
            Err(ProtocolProblem::MessageTypeUnknown { actual_code: 10 })
        );

        let mut oversized_length = encode(MessageType::Hello, 0, &[]).expect("valid frame");
        oversized_length[11] = 1;
        assert_eq!(
            decode(&oversized_length),
            Err(ProtocolProblem::PayloadLengthOutOfRange)
        );

        let mut invalid_sequence = encode(MessageType::Hello, 0, &[]).expect("valid frame");
        invalid_sequence[15] = 0x80;
        assert_eq!(
            decode(&invalid_sequence),
            Err(ProtocolProblem::OperationSequenceOutOfRange)
        );
    }
}
