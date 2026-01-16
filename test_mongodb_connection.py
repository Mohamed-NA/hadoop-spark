#!/usr/bin/env python3
"""
Test MongoDB connection and sample data.

This script validates connectivity to MongoDB Atlas and displays
sample data from the Airbnb dataset.

Exit codes:
    0: Success
    1: Connection failed
"""

import logging
import os
import sys
from typing import Optional, Any

from dotenv import load_dotenv

# Load environment variables from .env file
load_dotenv()

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(levelname)s: %(message)s'
)
logger = logging.getLogger(__name__)


class MongoDBConnectionTester:
    """Test MongoDB connectivity and data access."""
    
    # Configuration constants
    CONNECTION_TIMEOUT_MS = 10000
    DATABASE_NAME = 'sample_airbnb'
    COLLECTION_NAME = 'listingsAndReviews'
    
    def __init__(self, uri: str):
        """Initialize tester with connection URI."""
        self.uri = uri
        self.client = None
        
    def connect(self) -> bool:
        """Establish MongoDB connection."""
        try:
            from pymongo import MongoClient
            
            logger.info("Connecting to MongoDB Atlas...")
            logger.debug(f"URI: {self.uri}")
            
            self.client = MongoClient(
                self.uri, 
                serverSelectionTimeoutMS=self.CONNECTION_TIMEOUT_MS
            )
            
            # Test connection
            self.client.admin.command('ping')
            logger.info("✓ MongoDB connection successful!")
            return True
            
        except ImportError:
            logger.error("pymongo not installed. Install with: pip install pymongo")
            return False
        except Exception as e:
            logger.error(f"Connection failed: {e}")
            return False
    
    def get_document_count(self) -> Optional[int]:
        """Get document count from collection."""
        if not self.client:
            return None
        
        try:
            db = self.client[self.DATABASE_NAME]
            collection = db[self.COLLECTION_NAME]
            count = collection.count_documents({})
            logger.info(f"✓ Found {count:,} documents in {self.DATABASE_NAME}.{self.COLLECTION_NAME}")
            return count
        except Exception as e:
            logger.error(f"Failed to count documents: {e}")
            return None
    
    def display_sample_document(self) -> bool:
        """Retrieve and display sample document."""
        if not self.client:
            return False
        
        try:
            db = self.client[self.DATABASE_NAME]
            collection = db[self.COLLECTION_NAME]
            sample = collection.find_one()
            
            if not sample:
                logger.warning("No documents found in collection")
                return False
            
            logger.info("\n" + "=" * 80)
            logger.info("SAMPLE DOCUMENT")
            logger.info("=" * 80)
            
            # Display basic fields
            self._display_field(sample, '_id')
            self._display_field(sample, 'name')
            self._display_field(sample, 'property_type')
            self._display_field(sample, 'room_type')
            self._display_field(sample, 'price')
            self._display_field(sample, 'accommodates')
            self._display_field(sample, 'last_scraped')
            self._display_field(sample, 'number_of_reviews')
            
            # Display nested structures
            self._display_nested_field(sample, 'host', ['host_id', 'host_name', 'host_is_superhost'])
            self._display_nested_field(sample, 'address', ['street', 'market', 'country'])
            self._display_reviews(sample)
            
            return True
            
        except Exception as e:
            logger.error(f"Failed to retrieve sample document: {e}")
            return False
    
    @staticmethod
    def _display_field(doc: dict, field: str) -> None:
        """Display single field value."""
        value = doc.get(field, 'N/A')
        logger.info(f"{field}: {value}")
    
    @staticmethod
    def _display_nested_field(doc: dict, parent: str, fields: list) -> None:
        """Display nested field values."""
        if parent not in doc:
            return
        
        logger.info(f"\n{parent.capitalize()} info:")
        parent_obj = doc[parent]
        for field in fields:
            value = parent_obj.get(field, 'N/A') if isinstance(parent_obj, dict) else 'N/A'
            logger.info(f"  - {field}: {value}")
    
    @staticmethod
    def _display_reviews(doc: dict) -> None:
        """Display review information."""
        if 'reviews' not in doc:
            return
        
        reviews = doc['reviews']
        logger.info(f"\nReviews: {len(reviews)} embedded reviews")
        
        if reviews:
            first_review = reviews[0]
            comments = first_review.get('comments', 'N/A')
            preview = comments[:100] + '...' if len(str(comments)) > 100 else comments
            logger.info(f"  First review: {preview}")
    
    def close(self) -> None:
        """Close MongoDB connection."""
        if self.client:
            self.client.close()
    
    def __enter__(self):
        """Context manager entry."""
        self.connect()
        return self
    
    def __exit__(self, exc_type, exc_val, exc_tb):
        """Context manager exit."""
        self.close()


def main() -> int:
    """Main entry point."""
    uri = os.getenv('MONGODB_URI')
    
    if not uri:
        logger.error("ERROR: MONGODB_URI environment variable not set in .env file")
        return 1
    
    logger.info("=" * 80)
    logger.info("TESTING MONGODB CONNECTION")
    logger.info("=" * 80 + "\n")
    
    try:
        with MongoDBConnectionTester(uri) as tester:
            if not tester.connect():
                return 1
            
            count = tester.get_document_count()
            if count is None or count == 0:
                return 1
            
            if not tester.display_sample_document():
                return 1
        
        logger.info("\n" + "=" * 80)
        logger.info("✓ MONGODB CONNECTION TEST PASSED")
        logger.info("=" * 80)
        return 0
        
    except Exception as e:
        logger.error(f"\n✗ MONGODB CONNECTION TEST FAILED")
        logger.error(f"Unexpected error: {e}", exc_info=True)
        return 1


if __name__ == '__main__':
    sys.exit(main())

